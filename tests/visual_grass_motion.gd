extends SceneTree
## Fixed-camera walking probe; does not move, replace or reconfigure scenery.
var output: String = "/tmp/grass-motion"
func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="): output=arg.trim_prefix("--output=")
	call_deferred("run")
func shot(label: String) -> bool:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	return img!=null and not img.is_empty() and img.save_png(output.path_join(label+".png"))==OK
func run() -> void:
	root.size = Vector2i(640,360)
	DirAccess.make_dir_recursive_absolute(output)
	var scene = load("res://scenes/open_world_exploration.tscn").instantiate()
	root.add_child(scene)
	var started: int = Time.get_ticks_msec()
	while scene.preparing and Time.get_ticks_msec()-started<120000: await process_frame
	if scene.preparing: quit(1); return
	scene.select_quality(2)
	var initial: Vector2 = scene.presenter.origin.to_world(Vector2(scene.player.position.x,scene.player.position.z))
	var lod: int = scene.presenter.lod_transitions
	var ok: bool = await shot("00")
	var e := InputEventKey.new()
	e.physical_keycode = KEY_D
	e.pressed = true
	Input.parse_input_event(e)
	for i in range(6):
		for j in range(60): await physics_frame
		ok = (await shot("%02d"%(i+1))) and ok
	e.pressed=false
	Input.parse_input_event(e)
	var at: Vector2 = scene.presenter.origin.to_world(Vector2(scene.player.position.x,scene.player.position.z))
	print("GRASS_MOTION ",JSON.stringify({"captures":ok,"travel":initial.distance_to(at),"lod_transitions":scene.presenter.lod_transitions-lod,"health":scene.health,"chunks":scene.presenter.presented.size()}))
	scene.queue_free()
	for i in range(5): await process_frame
	quit(0 if ok else 1)
