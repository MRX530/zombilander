extends Node3D
## Bounded local wildlife. Stable spawn IDs and persistent deaths; no remote simulation yet.
const Behavior = preload("res://scripts/open_world/wildlife/animal_behavior.gd")
const Visual = preload("res://scripts/open_world/wildlife/animal_visual.gd")
const Grid = preload("res://scripts/open_world/core/chunk_coordinates.gd")
const INTERVAL: float = 0.20
const LIMIT: int = 12
const SPECIES = ["dog","chicken","chicken"] # preserve old seed slots; pig replaced by poultry
var animals: Dictionary = {}
var visuals: Dictionary = {}
var pool: Array[Node3D] = []
var visited: Dictionary = {}
var dead_ids: Dictionary = {}
var seed_value: int
var debt: float = 0.0
var far_debts: Dictionary = {}
var lod_tick: int = 0
var last_cells: Array = []
var advanced: bool = false
var alert_memory: Dictionary = {}
var barks: int = 0
var escapes: int = 0

func setup(value: int) -> void:
	seed_value = value

func sync(terrain,routes) -> void:
	var cells: Array = terrain.presented.keys()
	if cells==last_cells: return
	last_cells = cells.duplicate()
	for id in animals.keys():
		if not terrain.presented.has(Grid.cell_at(animals[id].position)):
			remove_animal(id,false)
	for cell in cells:
		if animals.size()>=LIMIT: break
		# deterministic resident wildlife; only killed animals never return.
		var rng = RandomNumberGenerator.new()
		rng.seed = hash([seed_value,cell.x,cell.y,0xa719])
		if rng.randf()>0.66: continue
		var species_slot: int = rng.randi_range(0,SPECIES.size()-1)
		var kind: String = SPECIES[species_slot]
		var count: int = 2 if species_slot==1 else 1
		for i in range(count):
			if animals.size()>=LIMIT: break
			var id: String = "animal:%d:%d:%d" % [cell.x,cell.y,i]
			if animals.has(id) or dead_ids.has(id): continue
			var p: Vector2 = Vector2(cell)*Grid.CHUNK_SIZE+Vector2(rng.randf_range(5,27),rng.randf_range(5,27))
			if routes.blocked_point(p): continue
			animals[id] = {"position":p,"home":p,"goal":p,"kind":kind,"hp":45.0 if kind=="pig" else (30.0 if kind=="dog" else 15.0),"clock":0.0,"state":"idle","facing":Vector2.DOWN,"noise":0.0}

func remove_animal(id: String,killed: bool) -> void:
	if killed: dead_ids[id] = true
	animals.erase(id)
	far_debts.erase(id)
	alert_memory.erase(id)
	release_visual(id)

func hurt(id: String,damage: float) -> void:
	if not animals.has(id): return
	animals[id].hp -= damage
	if animals[id].hp<=0.0: remove_animal(id,true)

func hunt(origin: Vector2,heading: Vector2,reach: float,damage: float,line_clear: Callable) -> Dictionary:
	var selected: String = ""
	var best: float = reach*reach
	for id in animals:
		var actor: Dictionary = animals[id]
		if actor.kind not in ["pig","chicken"]: continue
		var offset: Vector2 = actor.position-origin
		var d: float = offset.length_squared()
		if d>best or (d>0.001 and heading.dot(offset.normalized())<0.3): continue
		if not line_clear.call(origin,actor.position): continue
		selected = id
		best = d
	if selected.is_empty(): return {}
	var target: Dictionary = animals[selected]
	var result: Dictionary = {"id":selected,"position":target.position,"kind":target.kind,"killed":float(target.hp)<=damage}
	hurt(selected,damage)
	return result

func targets() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for id in animals:
		result.append({"id":id,"position":animals[id].position})
	return result

func step(delta: float,world,terrain,routes,focus: Vector2,_ambience,humans: Dictionary = {},hour: float = 12.0) -> void:
	sync(terrain,routes)
	debt += delta
	if debt<INTERVAL: return
	var step_dt: float = minf(debt,0.4)
	debt -= step_dt
	lod_tick += 1
	for id in animals:
		var a: Dictionary = animals[id]
		var p: Vector2 = a.position
		var dt: float = step_dt
		var threat: Vector2 = Vector2.INF
		var profile: Dictionary = Behavior.profile(a.kind)
		var radius: float = float(profile.sight) if advanced else 7.0
		var best: float = radius*radius
		var lo: Vector2i = Grid.cell_at(p-Vector2.ONE*radius)
		var hi: Vector2i = Grid.cell_at(p+Vector2.ONE*radius)
		for x in range(lo.x,hi.x+1):
			for y in range(lo.y,hi.y+1):
				var cell = Vector2i(x,y)
				if not world.active.has(cell): continue
				for z in world.active[cell].zombies.values():
					var d: float = p.distance_squared_to(z.position)
					if d<best and (not advanced or Behavior.perceive(p,z.position,radius,routes.clear_line)):
						best = d
						threat = z.position
		if advanced:
			var personal: float = float(profile.personal)
			if not threat.is_finite() and Behavior.perceive(p,focus,personal,routes.clear_line): threat = focus
			if not threat.is_finite():
				for human in humans.values():
					if Behavior.perceive(p,human.position,personal,routes.clear_line):
						threat = human.position
						break
			if threat.is_finite(): alert_memory[id] = {"position":threat,"remaining":float(profile.memory)}
			elif alert_memory.has(id):
				alert_memory[id].remaining -= step_dt
				if float(alert_memory[id].remaining)>0.0: threat = alert_memory[id].position
				else: alert_memory.erase(id)
		elif focus.distance_squared_to(p)<9.0 and not threat.is_finite(): threat = focus
		if not threat.is_finite() and p.distance_squared_to(focus)>35.0*35.0:
			far_debts[id] = minf(0.8,float(far_debts.get(id,0.0))+step_dt)
			if posmod(hash(id),3)!=posmod(lod_tick,3): continue
			dt = far_debts[id]
		else: dt = minf(0.8,step_dt+float(far_debts.get(id,0.0)))
		far_debts.erase(id)
		a.clock -= dt
		a.noise = maxf(0.0,float(a.noise)-dt)
		if threat.is_finite():
			a.state = "flee"
			var away: Vector2 = (p-threat).normalized()
			if away==Vector2.ZERO: away = Vector2.RIGHT
			if advanced:
				var home_cell: Vector2i = Grid.cell_at(a.home)
				var valid: Callable = func(goal: Vector2) -> bool: return Grid.cell_at(goal)==home_cell and terrain.presented.has(home_cell) and not routes.blocked_point(goal)
				var escape: Vector2 = Behavior.choose_escape(p,threat,a.home,valid,routes.clear_line)
				a.goal = escape
				if escape!=p: escapes += 1
			else: a.goal = p+away*6.0
			if a.kind=="dog" and a.noise<=0.0:
				world.report_activity(p,1,false)
				a.noise = 4.0
				barks += 1
		elif advanced and (a.clock<=0.0 or a.state=="flee"):
			var plan: Dictionary = Behavior.routine(a.kind,id,a.home,int(world.state.simulation_time),hour)
			a.clock = plan.clock
			a.state = plan.state
			a.goal = plan.goal if Grid.cell_at(plan.goal)==Grid.cell_at(a.home) else a.home
		elif a.clock<=0.0 or a.state=="flee":
			var rng = RandomNumberGenerator.new()
			rng.seed = hash([id,world.state.simulation_time])
			a.clock = rng.randf_range(2.0,6.0)
			a.state = ["walk","feed","idle"][rng.randi_range(0,2)]
			a.goal = a.home+Vector2.from_angle(rng.randf_range(0,TAU))*rng.randf_range(1,5)
		if a.state in ["walk","flee"]:
			var speed: float = Behavior.speed(a.kind,a.state) if advanced else (3.0 if a.state=="flee" else 0.85)
			var next: Vector2 = routes.advance(p,a.goal,a,speed*dt,id) if advanced else routes.advance(p,a.goal,a,speed*dt)
			# Keep residents in their original chunk so revisits cannot duplicate IDs.
			if Grid.cell_at(next)==Grid.cell_at(a.home) and terrain.presented.has(Grid.cell_at(next)):
				if next.distance_squared_to(p)>0.00001: a.facing = (next-p).normalized()
				a.position = next
	prepare_visuals(focus,terrain)

func release_visual(id: String) -> void:
	if not visuals.has(id): return
	var node: Node3D = visuals[id]
	node.hide()
	node.remove_meta("target_position")
	node.process_mode = Node.PROCESS_MODE_DISABLED
	pool.append(node)
	visuals.erase(id)

func prepare_visuals(focus: Vector2,terrain) -> void:
	var created: int = 0
	for id in animals:
		var a: Dictionary = animals[id]
		if a.position.distance_squared_to(focus)<=400.0:
			if not visuals.has(id):
				if created>=2: continue
				var animal_node: Node3D
				for cached in pool:
					if cached.kind==a.kind:
						animal_node = cached
						break
				if animal_node!=null:
					pool.erase(animal_node)
					animal_node.process_mode = Node.PROCESS_MODE_INHERIT
					animal_node.show()
				else:
					if pool.size()+visuals.size()>=LIMIT and not pool.is_empty():
						var expired: Node3D = pool.pop_front()
						expired.queue_free()
					animal_node = Visual.new()
					add_child(animal_node)
					animal_node.setup(a.kind)
				visuals[id] = animal_node
				created += 1
			var node: Node3D = visuals[id]
			var local: Vector2 = terrain.origin.to_local(a.position)
			var at = Vector3(local.x,terrain.field.height_at(a.position.x,a.position.y),local.y)
			if not node.has_meta("target_position") or node.position.distance_to(at)>3.0: node.position = at
			node.set_meta("target_position",at)
			node.set_meta("target_yaw",atan2(-a.facing.x,-a.facing.y))
			node.pose(a.state)
		elif visuals.has(id):
			release_visual(id)

func _process(delta: float) -> void:
	var weight: float = 1.0-exp(-12.0*delta)
	for node in visuals.values():
		node.position = node.position.lerp(node.get_meta("target_position",node.position),weight)
		node.rotation.y = lerp_angle(node.rotation.y,float(node.get_meta("target_yaw",node.rotation.y)),weight)

func catch_chicken(origin: Vector2,line_clear: Callable) -> String:
	for id in animals.keys():
		var a: Dictionary = animals[id]
		if a.kind=="chicken" and origin.distance_squared_to(a.position)<=2.4*2.4 and line_clear.call(origin,a.position):
			# Mark the wild identity removed permanently; the coop owns it now.
			remove_animal(id,true)
			return id
	return ""

func behavior_stats() -> Dictionary:
	return {"alerted":alert_memory.size(),"barks":barks,"escape_choices":escapes}
