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
	quit(0 if day and storm else 1)
