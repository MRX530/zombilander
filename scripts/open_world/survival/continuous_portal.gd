extends RefCounted
## Single bounded doorway adapter for the R15 pilot. The local pathfinder
## owns the actor only inside the authored doorway/ramp domain.
const Encounter = preload("res://scripts/open_world/survival/interior_encounter.gd")
const Grid = preload("res://scripts/open_world/core/chunk_coordinates.gd")
var encounter = Encounter.new()
var room: Node3D
var origin
var edge: float
var lower: float
var exit: Vector2
var retry: Dictionary = {}
var clock: float = 0.0
var scan: float = 0.0
var outdoor_steer: Callable
var site_cell: Vector2i
var upper_encounter = null

func setup(value: Node3D,presenter,steering: Callable) -> void:
	room = value
	outdoor_steer = steering
	origin = presenter.origin
	edge = room.room_depth*0.5
	var ramp: Node3D = room.get_node("ContinuousEntryRamp")
	var end: Vector3 = ramp.position+ramp.basis.y*0.08+ramp.basis.z*ramp.get_child(0).shape.size.z*0.5
	lower = end.y
	exit = Vector2(0,edge+1.42)
	encounter.routes.portal_depth = 1.8
	encounter.portal_height = height_at
	encounter.survivors.portal_height = height_at
	encounter.survivors.portal_exit = exit
	encounter.routes.update(room)
	site_cell = Grid.cell_at(world_at(exit))

func height_at(p: Vector2) -> float:
	return lerpf(0.018,lower,clampf((p.y-(edge-0.10))/1.90,0.0,1.0)) if p.y>edge-0.10 else 0.0

func local_at(p: Vector2) -> Vector2:
	var local: Vector2 = origin.to_local(p)
	var q: Vector3 = room.to_local(Vector3(local.x,room.global_position.y,local.y))
	return Vector2(q.x,q.z)

func world_at(p: Vector2) -> Vector2:
	var q: Vector3 = room.to_global(Vector3(p.x,0,p.y))
	return origin.to_world(Vector2(q.x,q.z))

# Resolve the actual doorway as an outdoor routing target, never as a fake
# player position. Only a goal already directed to this home is redirected.
func steer(p: Vector2,goal: Vector2,actor: Dictionary,amount: float,route_id: String = "") -> Vector2:
	var q: Vector2 = local_at(goal)
	if room.entrance_state in ["open","broken"] and p.distance_to(world_at(exit))<16.0 and absf(q.x)<room.room_width*0.5 and q.y>=-edge and q.y<=edge+1.8 and (not actor.has("task") or actor.task in ["scavenge","return_home","rest","flee"]):
		goal = world_at(exit)
	return outdoor_steer.call(p,goal,actor,amount,route_id)

func clear_bindings() -> void:
	# Break RefCounted callable cycles before scene teardown/unload.
	encounter.portal_height = Callable()
	encounter.survivors.portal_height = Callable()
	outdoor_steer = Callable()

func eligible(p: Vector2,player: Vector2) -> bool:
	return p.y>=edge+0.32 and p.y<=edge+1.50 and encounter.routes.free_point(p) and not encounter.occupied(p,0.55) and not encounter.survivors.occupied(p,0.55) and p.distance_to(player)>0.60

func admit(world,humans,site: String,player: Vector2,excluded_z: Dictionary={},excluded_h: Dictionary={}) -> void:
	if room.entrance_state not in ["open","broken"]: return
	var entrance: Vector2 = world_at(exit)
	var cell: Vector2i = Grid.cell_at(entrance)
	if world.active.has(cell):
		for id in world.active[cell].zombies:
			if encounter.members.size()+(upper_encounter.members.size() if upper_encounter!=null else 0)>=Encounter.LIMIT: break
			if excluded_z.has(id) or encounter.reserved.has(id) or (upper_encounter!=null and upper_encounter.reserved.has(id)) or float(retry.get(id,0.0))>clock: continue
			var z: Dictionary = world.active[cell].zombies[id]
			if z.has("continuous_residency") or z.position.distance_squared_to(entrance)>4.0: continue
			var p: Vector2 = local_at(z.position)
			if not eligible(p,player) or (float(z.get("memory",0.0))<=0.0 and not world.noise.audible_at(z.position)): continue
			if not encounter.attach_at(world,room,cell,id,p).is_empty():
				var member: Dictionary = encounter.members[id]
				member.last_seen = room.entry_point()
				member.last_player = true
				member.memory = 5.0
	for id in humans.active:
		if encounter.survivors.members.size()+(upper_encounter.survivors.members.size() if upper_encounter!=null else 0)>=2: break
		if excluded_h.has(id) or encounter.survivors.reserved.has(id) or (upper_encounter!=null and upper_encounter.survivors.reserved.has(id)) or float(retry.get(id,0.0))>clock: continue
		var h: Dictionary = humans.active[id]
		if float(h.hp)<=0.0 or h.has("continuous_residency") or h.position.distance_squared_to(entrance)>4.0 or not str(h.get("sheltered_site","")).is_empty(): continue
		var p: Vector2 = local_at(h.position)
		if not eligible(p,player): continue
		var plan: Dictionary = humans.scheduler.plans.get(id,{})
		if h.task!="flee" and not (h.task=="scavenge" and (plan.get("site","")==site or h.goal.distance_to(entrance)<2.0)) and not (h.task in ["return_home","rest"] and h.home.distance_to(entrance)<2.0): continue
		encounter.survivors.attach(humans,room,id,p,false)

func step(world,humans,site: String,player: Vector2,delta: float,excluded_z: Dictionary={},excluded_h: Dictionary={},allow_exit: bool=true,allow_admit: bool=true) -> float:
	clock += delta
	scan -= delta
	encounter.routes.update(room)
	if scan<=0.0:
		scan = 0.10
		for id in retry.keys():
			if float(retry[id])<=clock: retry.erase(id)
			if allow_admit: admit(world,humans,site,player,excluded_z,excluded_h)
	# Pursuit beyond the lane uses a route goal, never an attack target.
	var player_outside: bool = allow_exit and (player.y>exit.y+0.6 or player.y< -edge or absf(player.x)>room.room_width*0.5)
	encounter.portal_exit_goal = exit if player_outside and room.entrance_state in ["open","broken"] else Vector2.INF
	var damage: float = encounter.step(world,room,player,delta,humans)
	encounter.survivors.step(humans,world,room,encounter,site,player,delta)
	for id in encounter.members.keys():
		var member: Dictionary = encounter.members[id]
		if member.get("vertical_managed",false) or member.get("vertical_engaged",false): continue
		var p: Vector2 = member.position
		if p.y<edge+1.12 or not player_outside or not member.last_player: continue
		if room.entrance_state not in ["open","broken"]: continue
		if not world.active.has(member.cell) or not world.active[member.cell].zombies.has(id): continue
		var at: Vector2 = world_at(p)
		var destination:Vector2i=Grid.cell_at(at)
		if not world.active.has(destination):continue
		var z: Dictionary = world.active[member.cell].zombies[id]
		if destination!=member.cell:
			if world.active[destination].zombies.has(id):continue
			world.active[destination].zombies[id]=z
			world.active[member.cell].zombies.erase(id)
			world.dirty[destination]=true
		z.position = at
		z.target = world_at(player)
		z.memory = 5.0
		z.windup = 0.0
		world.dirty[member.cell] = true
		member.node.queue_free()
		encounter.members.erase(id)
		encounter.reserved.erase(id)
		retry[id] = clock+3.0
	for id in encounter.survivors.members.keys():
		var member: Dictionary = encounter.survivors.members[id]
		if member.get("vertical_managed",false) or member.get("vertical_engaged",false) or member.mode!="retreat" or member.position.y<edge+1.12 or room.entrance_state not in ["open","broken"]: continue
		if humans.active.has(id):
			humans.active[id].position = world_at(member.position)
		encounter.survivors.release_one(humans,id)
		retry[id] = clock+18.0
	# Damage is evaluated against the actual player point.
	return damage
