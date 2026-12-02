extends Node3D
## Bounded local wildlife. Stable spawn IDs and persistent deaths; no remote simulation yet.
const Visual = preload("res://scripts/open_world/wildlife/animal_visual.gd")
const Grid = preload("res://scripts/open_world/core/chunk_coordinates.gd")
const INTERVAL: float = 0.20
const LIMIT: int = 12
const SPECIES = ["dog","chicken","pig"]
var animals: Dictionary = {}
var visuals: Dictionary = {}
var pool: Array[Node3D] = []
var visited: Dictionary = {}
var dead_ids: Dictionary = {}
var seed_value: int
var debt: float = 0.0
var last_cells: Array = []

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
		var kind: String = SPECIES[rng.randi_range(0,2)]
		var count: int = 2 if kind=="chicken" else 1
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
	release_visual(id)

func hurt(id: String,damage: float) -> void:
	if not animals.has(id): return
	animals[id].hp -= damage
	if animals[id].hp<=0.0: remove_animal(id,true)

func targets() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for id in animals:
		result.append({"id":id,"position":animals[id].position})
	return result

func step(delta: float,world,terrain,routes,focus: Vector2,ambience) -> void:
	sync(terrain,routes)
	debt += delta
	if debt<INTERVAL: return
	var dt: float = minf(debt,0.4)
	debt -= dt
	for id in animals:
		var a: Dictionary = animals[id]
		var p: Vector2 = a.position
		a.clock -= dt
		a.noise = maxf(0.0,float(a.noise)-dt)
		var threat: Vector2 = Vector2.INF
		var best: float = 49.0
		var lo: Vector2i = Grid.cell_at(p-Vector2.ONE*7.0)
		var hi: Vector2i = Grid.cell_at(p+Vector2.ONE*7.0)
		for x in range(lo.x,hi.x+1):
			for y in range(lo.y,hi.y+1):
				var cell = Vector2i(x,y)
				if not world.active.has(cell): continue
				for z in world.active[cell].zombies.values():
					var d: float = p.distance_squared_to(z.position)
					if d<best:
						best = d
						threat = z.position
		if focus.distance_squared_to(p)<9.0 and not threat.is_finite(): threat = focus
		if threat.is_finite():
			a.state = "flee"
			var away: Vector2 = (p-threat).normalized()
			if away==Vector2.ZERO: away = Vector2.RIGHT
			a.goal = p+away*6.0
			if a.kind=="dog" and a.noise<=0.0:
				world.report_activity(p,1,false)
				a.noise = 4.0
		elif a.clock<=0.0 or a.state=="flee":
			var rng = RandomNumberGenerator.new()
			rng.seed = hash([id,world.state.simulation_time])
			a.clock = rng.randf_range(2.0,6.0)
			a.state = ["walk","feed","idle"][rng.randi_range(0,2)]
			a.goal = a.home+Vector2.from_angle(rng.randf_range(0,TAU))*rng.randf_range(1,5)
		if a.state in ["walk","flee"]:
			var speed: float = 3.0 if a.state=="flee" else 0.85
			var next: Vector2 = routes.advance(p,a.goal,a,speed*dt)
			# Keep residents in their original chunk so revisits cannot duplicate IDs.
			if Grid.cell_at(next)==Grid.cell_at(a.home) and terrain.presented.has(Grid.cell_at(next)):
				if next.distance_squared_to(p)>0.00001: a.facing = (next-p).normalized()
				a.position = next
	prepare_visuals(focus,terrain)

func release_visual(id: String) -> void:
	if not visuals.has(id): return
	var node: Node3D = visuals[id]
	node.hide()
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
				var node: Node3D
				for cached in pool:
					if cached.kind==a.kind:
						node = cached
						break
				if node!=null:
					pool.erase(node)
					node.process_mode = Node.PROCESS_MODE_INHERIT
					node.show()
				else:
					if pool.size()+visuals.size()>=LIMIT and not pool.is_empty():
						var expired: Node3D = pool.pop_front()
						expired.queue_free()
					node = Visual.new()
					add_child(node)
					node.setup(a.kind)
				visuals[id] = node
				created += 1
			var node: Node3D = visuals[id]
			var local: Vector2 = terrain.origin.to_local(a.position)
			node.position = Vector3(local.x,terrain.field.height_at(a.position.x,a.position.y),local.y)
			node.rotation.y = atan2(-a.facing.x,-a.facing.y)
			node.pose(a.state)
		elif visuals.has(id):
			release_visual(id)
