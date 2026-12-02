extends Node3D
const Actor = preload("res://scripts/open_world/population/zombie_actor.gd")
const WorldModel = preload("res://scripts/open_world/chunk_world.gd")
const TerrainPresenter = preload("res://scripts/open_world/terrain/chunk_presenter.gd")
const Routes = preload("res://scripts/open_world/navigation/local_routes.gd")
var actors: Dictionary = {}
var pool: Array[Node3D] = []
var routes = Routes.new()
var last_cells: Array = []
var model: WorldModel
var terrain: TerrainPresenter
var capacity: int = 24
var visual_radius: float = 23.0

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
	for cell in cells:
		for building in model.active[cell].buildings:
			var half: Vector2 = building.footprint*0.5+Vector2.ONE*0.35
			routes.obstacles.append(Rect2(building.position-half,half*2.0))
		var node: Node3D = terrain.presented[cell]
		for tree in node.get_meta("trees",[]):
			routes.obstacles.append(Rect2(tree.position-Vector2.ONE*0.57,Vector2.ONE*1.14))
		for prop in node.get_meta("roadside_props",[]):
			if prop.solid:
				var rect: Rect2 = prop.rect
				routes.obstacles.append(rect.grow(0.35))
	routes.rebuild_index()

func simulation_context(target: Vector2) -> Dictionary:
	update_obstacles()
	return {"target":target,"line_clear":routes.clear_line,"steer":routes.advance,"available":func(cell: Vector2i) -> bool: return terrain.presented.has(cell)}

func sync_visuals(focus: Vector2,delta: float,attacks: Array[String]) -> void:
	var candidates: Array[Dictionary] = []
	for cell in terrain.presented:
		if not model.active.has(cell): continue
		for id in model.active[cell].zombies:
			var z: Dictionary = model.active[cell].zombies[id]
			var d: float = focus.distance_squared_to(z.position)
			if d<=visual_radius*visual_radius:
				candidates.append({"id":id,"data":z,"distance":d})
	candidates.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		if a.distance!=b.distance: return a.distance<b.distance
		return a.id<b.id)
	var wanted: Dictionary = {}
	for i in range(mini(capacity,candidates.size())):
		wanted[candidates[i].id] = candidates[i].data
	for id in actors.keys():
		if not wanted.has(id):
			var node: Node3D = actors[id]
			node.hide()
			node.process_mode = Node.PROCESS_MODE_DISABLED
			node.visual.cancel_strike()
			node.visual.reset_animation_lod()
			node.visual.set_frozen(true)
			pool.append(node)
			actors.erase(id)
	var created: int = 0
	for id in wanted:
		if not actors.has(id):
			if created>=2: continue
			var actor: Node3D
			if pool.is_empty():
				actor = Actor.new()
				add_child(actor)
				actor.setup()
			else:
				actor = pool.pop_back()
				actor.initialized = false
				actor.process_mode = Node.PROCESS_MODE_INHERIT
				actor.visual.set_frozen(false)
				actor.show()
			actor.visual.set_variant(4+posmod(hash(id),4))
			actors[id] = actor
			created += 1
		var data: Dictionary = wanted[id]
		var p: Vector2 = data.position
		var local: Vector2 = terrain.origin.to_local(p)
		var height: float = terrain.field.height_at(p.x,p.y)
		actors[id].display(Vector3(local.x,height,local.y),data.get("facing",Vector2.ZERO),delta,attacks.has(id),focus.distance_squared_to(p))
