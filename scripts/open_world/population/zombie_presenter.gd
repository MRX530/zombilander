extends Node3D
const Actor = preload("res://scripts/open_world/population/zombie_actor.gd")
const WorldModel = preload("res://scripts/open_world/chunk_world.gd")
const TerrainPresenter = preload("res://scripts/open_world/terrain/chunk_presenter.gd")
const Routes = preload("res://scripts/open_world/navigation/local_routes.gd")
var actors: Dictionary = {}
var pool: Array[Node3D] = []
var dying: Dictionary = {}
var routes = Routes.new()
var last_cells: Array = []
var model: WorldModel
var terrain: TerrainPresenter
var capacity: int = 24
var visual_radius: float = 23.0
var candidate_cells: int = 0
var candidate_actors: int = 0
const MAX_DYING: int = 4

func setup(world: WorldModel,presenter: TerrainPresenter) -> void:
	model = world
	terrain = presenter
	if OS.has_feature("mobile"):
		capacity = 12
		visual_radius = 19.0

func update_obstacles() -> void:
	var cells: Array = terrain.presented.keys()
	if cells==last_cells: return
	last_cells = cells.duplicate()
	routes.obstacles.clear()
	var open_sites:Dictionary={}
	var counted:Dictionary={}
	# Shared forecourts have one physical node, possibly hosted in another
	# active chunk. Collect their true blockers before processing replicas.
	for cell in cells:
		var node:Node3D=terrain.presented[cell]
		for child in node.get_children():
			if child.get_meta("walkable_forecourt",false):
				open_sites[child.get_meta("building_id","")]=true
				for rect in child.get_meta("forecourt_obstacles",[]):
					routes.obstacles.append(rect.grow(0.35))
	for cell in cells:
		var node:Node3D=terrain.presented[cell]
		for building in model.active[cell].buildings:
			if open_sites.has(building.id) or counted.has(building.id):continue
			counted[building.id]=true
			var half: Vector2 = building.footprint*0.5+Vector2.ONE*0.35
			routes.obstacles.append(Rect2(building.position-half,half*2.0))
		for tree in node.get_meta("trees",[]):
			routes.obstacles.append(Rect2(tree.position-Vector2.ONE*0.57,Vector2.ONE*1.14))
		for fixture in node.get_meta("town_solids",[]):
			routes.obstacles.append(fixture.grow(0.35))
		for prop in node.get_meta("roadside_props",[]):
			if prop.solid:
				var rect: Rect2 = prop.rect
				routes.obstacles.append(rect.grow(0.35))
	routes.rebuild_index()

func simulation_context(target: Vector2) -> Dictionary:
	update_obstacles()
	return {"target":target,"line_clear":routes.clear_line,"steer":routes.advance,"available":func(cell: Vector2i) -> bool: return terrain.presented.has(cell)}

func sync_visuals(focus: Vector2,delta: float,attacks: Array[String],excluded: Dictionary = {}) -> void:
	for id in dying.keys():
		dying[id].remaining -= delta
		if dying[id].remaining<=0.0:
			recycle(dying[id].node)
			dying.erase(id)
	var candidates: Array[Dictionary] = []
	candidate_cells = 0
	candidate_actors = 0
	# A cell outside the maximum presentation radius cannot contain a candidate.
	# Retain the existing hysteresis, sort order and logical population.
	var radius: Vector2 = Vector2.ONE*(visual_radius+2.0)
	var low: Vector2i = WorldModel.cell_at(focus-radius)
	var high: Vector2i = WorldModel.cell_at(focus+radius)
	for cell in terrain.presented:
		if cell.x<low.x or cell.x>high.x or cell.y<low.y or cell.y>high.y: continue
		if not model.active.has(cell): continue
		candidate_cells += 1
		for id in model.active[cell].zombies:
			if excluded.has(id): continue
			candidate_actors += 1
			var z: Dictionary = model.active[cell].zombies[id]
			var d: float = focus.distance_squared_to(z.position)
			var reach: float = visual_radius+2.0 if actors.has(id) else visual_radius
			if d<=reach*reach:
				candidates.append({"id":id,"data":z,"distance":d-16.0 if actors.has(id) else d})
	candidates.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		if a.distance!=b.distance: return a.distance<b.distance
		return a.id<b.id)
	var wanted: Dictionary = {}
	for i in range(mini(capacity,candidates.size())):
		wanted[candidates[i].id] = candidates[i].data
	for id in actors.keys():
		if not wanted.has(id):
			var node: Node3D = actors[id]
			actors.erase(id)
			# If the last known chunk is still active, distinguish real death
			# from the actor merely leaving the visible budget.
			var old_cell: Vector2i = node.get_meta("cell",Vector2i(2147483647,2147483647))
			var exists: bool = false
			for cell in model.active:
				if model.active[cell].zombies.has(id):
					exists = true
					break
			if not exists and model.active.has(old_cell): retire(id,node)
			else: recycle(node)
	var created: int = 0
	for id in wanted:
		if not actors.has(id):
			if created>=2 or actors.size()+dying.size()>=capacity: continue
			var variant: int = posmod(hash(id),4)
			var actor: Node3D
			for cached in pool:
				if int(cached.get_meta("variant",-1))==variant:
					actor = cached
					break
			if actor==null:
				if pool.size()+actors.size()+dying.size()>=capacity and not pool.is_empty():
					var expired: Node3D = pool.pop_front()
					expired.queue_free()
				actor = create_actor(variant)
			else:
				pool.erase(actor)
				actor.initialized = false
				actor.process_mode = Node.PROCESS_MODE_INHERIT
				actor.visual.set_frozen(false)
				actor.show()
			actor.visual.set_variant(4+posmod(hash(id),4))
			actor.visual.hit_timer = 0.0
			actor.remove_meta("last_hp")
			actors[id] = actor
			created += 1
		var data: Dictionary = wanted[id]
		var p: Vector2 = data.position
		var local: Vector2 = terrain.origin.to_local(p)
		var height: float = terrain.surface_height_at(p)
		var node: Node3D = actors[id]
		var hp: float = float(data.get("hp",60.0))
		if hp<float(node.get_meta("last_hp",hp)): node.impact()
		node.set_meta("last_hp",hp)
		node.set_meta("cell",WorldModel.cell_at(p))
		node.display(Vector3(local.x,height,local.y),data.get("facing",Vector2.ZERO),delta,attacks.has(id),focus.distance_squared_to(p),float(data.get("windup",0.0))>0.0,float(data.get("windup",0.0)),float(data.get("cooldown",0.0)))

func create_actor(variant: int) -> Node3D:
	var actor := Actor.new()
	add_child(actor)
	actor.setup(variant)
	return actor

func warm_variant(variant: int) -> void:
	if actors.size()+dying.size()+pool.size()>=capacity: return
	for cached in pool:
		if int(cached.get_meta("variant",-1))==variant: return
	var actor := create_actor(variant)
	actor.visual.reset_actor_pose()
	recycle(actor)

func recycle(node: Node3D) -> void:
	node.hide()
	node.process_mode = Node.PROCESS_MODE_DISABLED
	node.visual.cancel_strike()
	node.reset_response()
	node.visual.reset_animation_lod()
	node.visual.set_frozen(true)
	node.initialized = false
	pool.append(node)

func retire(id: String,node: Node3D) -> void:
	if dying.size()>=MAX_DYING:
		var oldest: String = dying.keys()[0]
		recycle(dying[oldest].node)
		dying.erase(oldest)
	dying[id] = {"node":node,"remaining":node.begin_retirement()}

func recenter_deaths(shift: Vector2) -> void:
	for entry in dying.values(): entry.node.position -= Vector3(shift.x,0,shift.y)

func react_to_hit(id: String,killed: bool,direction: Vector3 = Vector3.ZERO) -> void:
	if not actors.has(id): return
	var node: Node3D = actors[id]
	if killed:
		actors.erase(id)
		retire(id,node)
	else:
		node.impact(direction)
		# Do not replay the same HP change at the next population update.
		for cell in model.active:
			if model.active[cell].zombies.has(id):
				node.set_meta("last_hp",float(model.active[cell].zombies[id].hp))
				break
