extends SceneTree
const Grid = preload("res://scripts/open_world/core/chunk_coordinates.gd")
const Vegetation = preload("res://scripts/open_world/generation/vegetation_layout.gd")
const Cover = preload("res://scripts/open_world/generation/ground_cover_layout.gd")
const Roadside = preload("res://scripts/open_world/generation/roadside_layout.gd")
const Exploration = preload("res://scripts/open_world/exploration.gd")
const WorldModel = preload("res://scripts/open_world/chunk_world.gd")
const Humans = preload("res://scripts/open_world/survivors/survivor_population.gd")
const Simulation = preload("res://scripts/open_world/simulation/global_simulation.gd")
const Survival = preload("res://scripts/open_world/survival/player_survival.gd")
var checks: int = 0
var failures: int = 0
func check(ok: bool,label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+label)
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	# This test covers the legacy procedural terrain/vegetation contract.
	# The finite Las Palmas town has its own open_world_town regression suite.
	var legacy = WorldModel.new(194,2)
	Exploration.pending_session = {"world":legacy,"humans":Humans.new(194),"simulation":Simulation.new(),"survival":Survival.new(),"position":Vector2(16,16)}
	var scene = load("res://scenes/open_world_exploration.tscn").instantiate()
	root.add_child(scene)
	scene.set_physics_process(false)
	var presenter = scene.presenter
	var start = Vector2(16,16)
	var expected: int = scene.world.expected_chunks(start)
	check(presenter.presented.size()==expected and presenter.presented.has(Vector2i.ZERO),"initial neighborhood")
	for i in range(10): presenter.sync_at(start,2)
	check(presenter.presented.size()==expected and presenter.presented.size()==scene.world.active.size(),"physical window matches logical window")
	check(scene.footprint_loaded(start,0.0,Vector3(1.65,1.45,3.70)),"vehicle fits in loaded neighborhood")
	check(not scene.footprint_loaded(Vector2(10000,10000),0.0,Vector3(1.65,1.45,3.70)),"vehicle cannot occupy unloaded terrain")
	var first_chunk: Node3D = presenter.presented[Vector2i.ZERO]
	var vegetation = Vegetation.new(scene.world_seed)
	var clear: bool = true
	var total: int = 0
	var cover_total: int = 0
	var cover_ok: bool = true
	var cover_layout = Cover.new(scene.world_seed)
	var roadside = Roadside.new(scene.world_seed)
	var prop_total: int = 0
	var props_ok: bool = true
	for cell in presenter.presented:
		var chunk: Node3D = presenter.presented[cell]
		var trees: Array = chunk.get_meta("trees")
		var buildings: Array = scene.world.active[cell].buildings
		if trees!=vegetation.describe(cell,buildings): clear = false
		var cover: Dictionary = chunk.get_meta("cover_data")
		var props: Array = chunk.get_meta("roadside_props")
		if props!=roadside.describe(cell,buildings,trees) or props.size()>Roadside.MAX_PROPS: props_ok = false
		prop_total += props.size()
		var prop_nodes: int = 0
		for child in chunk.get_children():
			if child.has_meta("roadside_prop"):
				prop_nodes += 1
				if child.find_children("*","StaticBody3D",true,false).is_empty(): props_ok = false
		if prop_nodes!=props.size(): props_ok = false
		if cover!=cover_layout.describe(cell,buildings,trees,props): cover_ok = false
		for kind in cover:
			for item in cover[kind]:
				cover_total += 1
				var point: Vector2 = item.position
				if Grid.cell_at(point)!=cell or not cover_layout.clear_at(point,buildings,trees,0.15): cover_ok = false
		for tree in trees:
			total += 1
			var p: Vector2 = tree.position
			if Grid.cell_at(p)!=cell or presenter.roads.reserved(p.x,p.y,1.6): clear = false
			for building in buildings:
				var d: Vector2 = (p-building.position).abs()
				var half: Vector2 = building.footprint*0.5+Vector2.ONE*2.0
				if d.x<half.x and d.y<half.y: clear = false
	check(clear and total>0,"vegetation deterministic and avoids roads and buildings")
	check(cover_ok and cover_total>100,"dense deterministic ground cover outside reserved areas")
	check(props_ok and prop_total>0,"deterministic roadside props with solid bodies")
	scene.zombies.update_obstacles()
	var obstacles_ok: bool = true
	for cell in presenter.presented:
		for prop in presenter.presented[cell].get_meta("roadside_props",[]):
			if prop.solid and not scene.zombies.routes.blocked_point(prop.position): obstacles_ok = false
	check(obstacles_ok,"NPC routes account for roadside solids")
	for i in range(4): await physics_frame
	for i in range(50):
		await physics_frame
		scene.player.move_input(Vector3.ZERO,false,1.0/60.0)
	check(scene.player.is_on_floor() and scene.player.position.y>-6.0,"player lands on actual terrain")
	var before: Vector3 = scene.player.position
	for i in range(30):
		await physics_frame
		scene.player.move_input(Vector3(0,0,1),false,1.0/60.0)
	check(scene.player.position.distance_to(before)>1.0,"physical exploration movement")
	var sample: Dictionary = {}
	for cell in scene.world.active:
		var buildings: Array = scene.world.active[cell].buildings
		if not buildings.is_empty():
			sample = buildings[0]
			break
	if sample.is_empty():
		# Find a known generated plot without relying on the initial window.
		for x in range(-10,11):
			for z in range(-10,11):
				var data: Dictionary = scene.world.generate(Vector2i(x,z))
				if not data.buildings.is_empty():
					sample = data.buildings[0]
					break
			if not sample.is_empty(): break
	if not sample.is_empty():
		var p: Vector2 = sample.position
		presenter.sync_at(p,9)
		for i in range(4): await physics_frame
		var query = PhysicsRayQueryParameters3D.create(Vector3(p.x,float(sample.floor_y)+float(sample.height)+3.0,p.y),Vector3(p.x,float(sample.floor_y)+0.1,p.y))
		var hit: Dictionary = scene.get_world_3d().direct_space_state.intersect_ray(query)
		check(not hit.is_empty() and hit.collider.get_meta("kind","")=="Building","solid building collider")
	else:
		check(false,"building sample required")
	presenter.sync_at(Vector2(1000,-1000),2)
	check(presenter.presented.size()==2 and not presenter.presented.has(Vector2i.ZERO) and (not is_instance_valid(first_chunk) or first_chunk.get_parent()==null),"old chunk nodes detach immediately")
	for i in range(ceili(float(expected)/2.0)): presenter.sync_at(start,2)
	check(presenter.presented.has(Vector2i.ZERO) and presenter.presented.size()==expected,"return regenerates scene")
	check(ProjectSettings.get_setting("application/run/main_scene")=="res://scenes/main_menu.tscn" and ResourceLoader.exists("res://scenes/arena.tscn"),"both modes accessible from launcher")
	scene.queue_free()
	await process_frame
	print("Open world exploration: %d checks, %d failures" % [checks,failures])
	quit(0 if failures==0 else 1)
