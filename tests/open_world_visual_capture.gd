extends SceneTree
const Terrain = preload("res://scripts/open_world/terrain/terrain_chunk.gd")
func _initialize() -> void:
	call_deferred("run")
func capture_file(filename: String) -> bool:
	for i in range(4): await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	return image!=null and not image.is_empty() and image.save_png("res://build/evidence/"+filename)==OK
func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build/evidence"))
	root.size = Vector2i(1280,720)
	var scene = load("res://scenes/open_world_exploration.tscn").instantiate()
	root.add_child(scene)
	var deadline: int = Time.get_ticks_msec()+60000
	while scene.preparing and Time.get_ticks_msec()<deadline: await process_frame
	if scene.preparing:
		push_error("FAIL: open-world warmup timeout")
		quit(1)
		return
	scene.set_physics_process(false)
	scene.set_process(false)
	scene.select_quality(2)
	var day: bool = await capture_file("ow-01-default.png")
	scene.environment.fog_density = 0.012
	scene.environment.fog_light_color = Color("#647580")
	scene.sun.light_energy = 0.45
	scene.environment.ambient_light_energy = 0.38
	Terrain.biome_material().set_shader_parameter("wetness",1.0)
	var storm: bool = await capture_file("ow-02-storm-material.png")
	scene.queue_free()
	await process_frame
	var room = preload("res://scripts/open_world/survival/interior_room.gd").new()
	root.add_child(room)
	var architecture = preload("res://scripts/open_world/generation/building_architecture.gd")
	var profile: Dictionary = architecture.describe({"id":"capture_house","kind":"house","footprint":Vector2(6.5,8),"height":3.25,"facing":Vector2.DOWN,"variant":0})
	room.setup_architecture(Vector3.ZERO,"house","capture_house",194,0,profile,true)
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 10.5
	camera.position = Vector3(8,13,10)
	camera.look_at(Vector3(0,0.4,0))
	camera.make_current()
	var world_env := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#343b3c")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#a8b9c8")
	env.ambient_light_energy = 0.31
	world_env.environment = env
	root.add_child(world_env)
	room.refresh_atmosphere(12.0,0,2)
	var indoor_day: bool = await capture_file("int12-house-day.png")
	room.set_fixture("window_left","barred")
	env.ambient_light_energy = 0.19
	room.refresh_atmosphere(0.0,2,2)
	var indoor_night: bool = await capture_file("int12-house-night.png")
	room.free()
	var spec = preload("res://resources/open_world/scale_v3.tres")
	var assembly = preload("res://scripts/open_world/scale/scale_assembly.gd").new()
	var detail = preload("res://scripts/open_world/terrain/architectural_detail.gd").new()
	root.add_child(assembly)
	assembly.setup(spec,"house",2)
	assembly.apply_world_finish()
	assembly.add_child(detail)
	var dimensions: Vector3 = spec.dimensions("house",2)
	detail.setup({"id":"capture_pilot","kind":"house","footprint":Vector2(dimensions.x,dimensions.z),"height":dimensions.y,"facing":Vector2.DOWN,"variant":2,"scale_v3":true},true)
	var light := DirectionalLight3D.new()
	root.add_child(light)
	light.rotation_degrees = Vector3(-50,-35,0)
	light.light_energy = 1.05
	light.shadow_enabled = true
	env.ambient_light_energy = 0.45
	camera.size = 15.0
	camera.position = Vector3(12,10,14)
	camera.look_at(Vector3(0,1.8,0))
	var pilot_house: bool = await capture_file("int12-exterior-pilot.png")
	assembly.free()
	var regional = preload("res://scripts/open_world/terrain/building_visual.gd").new()
	root.add_child(regional)
	regional.setup({"id":"capture_regional","cell":Vector2i.ZERO,"position":Vector2.ZERO,"footprint":Vector2(6.5,8),"height":3.25,"floor_y":0.0,"foundation_y":-0.45,"facing":Vector2.DOWN,"variant":0,"kind":"house"})
	camera.size = 13.0
	camera.look_at(Vector3(0,1.6,0))
	var regional_house: bool = await capture_file("int12-exterior-regional.png")
	regional.free()
	var vehicles: Array[Node3D] = []
	var roadside = preload("res://scripts/open_world/terrain/roadside_visual.gd")
	var kit = preload("res://scripts/open_world/terrain/vehicle_mesh.gd")
	for i in range(3):
		var kind: String = ["sports","pickup","truck"][i]
		var car = roadside.new()
		root.add_child(car)
		car.position = Vector3((float(i)-1.0)*3.6,0,0)
		car.make_vehicle(kind,kit.SIZES[kind],i,true)
		vehicles.append(car)
	camera.size = 13.5
	camera.position = Vector3(8,8,12)
	camera.look_at(Vector3(0,0.8,0))
	var vehicle_lineup: bool = await capture_file("int13-vehicles.png")
	for car in vehicles: car.free()
	var realistic = preload("res://scripts/open_world/terrain/realistic_assets.gd")
	var showcase := Node3D.new()
	root.add_child(showcase)
	var expected: Array[Vector3] = [Vector3(1.9,1.45,4.55),Vector3(1.2,3.9,1.2),Vector3(1.65,1.1,0.95),Vector3(1.1,0.8,0.65),Vector3(0.48,0.95,0.50)]
	var all_models: bool = true
	for i in range(realistic.KEYS.size()):
		var anchor := Node3D.new()
		showcase.add_child(anchor)
		anchor.position = Vector3((float(i)-2.0)*2.6,0,0)
		var fitted: Node3D = realistic.fit(anchor,realistic.KEYS[i],expected[i])
		all_models = all_models and fitted!=null
	camera.size = 15.0
	camera.position = Vector3(6,8,14)
	camera.look_at(Vector3(0,0.9,0))
	var external_lineup: bool = await capture_file("int17-realistic-assets.png")
	showcase.free()
	light.free()
	camera.free()
	world_env.free()
	quit(0 if day and storm and indoor_day and indoor_night and pilot_house and regional_house and vehicle_lineup and external_lineup and (all_models or OS.get_environment("REQUIRE_REALISTIC_ASSETS")!="1") else 1)
