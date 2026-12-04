extends SceneTree
## Reproducible comparison viewpoints and actual physical movement.
var output: String = "/tmp/exterior-play"
func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="): output = arg.trim_prefix("--output=")
	call_deferred("run")
func shot(name_value: String) -> bool:
	for i in range(2): await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	return img!=null and not img.is_empty() and img.save_png(output.path_join(name_value+".png"))==OK
func key(down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = KEY_D
	e.pressed = down
	Input.parse_input_event(e)
func run() -> void:
	root.size = Vector2i(960,540)
	DirAccess.make_dir_recursive_absolute(output)
	var scene = load("res://scenes/open_world_exploration.tscn").instantiate()
	root.add_child(scene)
	var start: int = Time.get_ticks_msec()
	while scene.preparing and Time.get_ticks_msec()-start<90000: await process_frame
	if scene.preparing:
		push_error("FAIL: exterior warmup timeout")
		quit(1)
		return
	scene.select_quality(2)
	var initial: Vector3 = scene.player.position
	key(true)
	for i in range(90): await physics_frame
	key(false)
	var travel: float = scene.player.position.distance_to(initial)
	var gameplay: bool = await shot("walk")
	scene.set_physics_process(false)
	scene.set_process(false)
	scene.survival_hud.hide()
	for x in [-10.0,48.0]:
		var z: float = scene.presenter.roads.centerline(1,0,x)
		var p: Vector2 = scene.presenter.origin.to_local(Vector2(x,z))
		var center := Vector3(p.x,scene.presenter.field.height_at(x,z),p.y)
		scene.camera.size = 21.0
		scene.camera.position = center+Vector3(12,18,12)
		scene.camera.look_at(center)
		gameplay = (await shot("road" if x<0 else "crossing")) and gameplay
	print("STREET_PLAY ",JSON.stringify({"travel_m":travel,"hp":scene.health,"dead":scene.dead,"chunks":scene.presenter.presented.size(),"captures":gameplay}))
	var ok: bool = gameplay and travel>1.0 and not scene.dead
	scene.queue_free()
	for i in range(12): await process_frame
	await create_timer(0.25).timeout
	quit(0 if ok else 1)
