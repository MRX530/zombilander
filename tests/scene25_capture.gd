extends SceneTree
var output: String = "/tmp/scene25"
func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="): output = arg.trim_prefix("--output=")
	call_deferred("run")
func shot(label: String) -> bool:
	for i in range(2): await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	return img!=null and not img.is_empty() and img.save_png(output.path_join(label+".png"))==OK
func run() -> void:
	root.size = Vector2i(960,540)
	DirAccess.make_dir_recursive_absolute(output)
	var scene = load("res://scenes/open_world_exploration.tscn").instantiate()
	root.add_child(scene)
	var start: int = Time.get_ticks_msec()
	while scene.preparing and Time.get_ticks_msec()-start<90000: await process_frame
	if scene.preparing:
		push_error("FAIL: warmup")
		quit(1)
		return
	scene.select_quality(2)
	var initial: Vector3 = scene.player.position
	var key := InputEventKey.new()
	key.physical_keycode = KEY_D
	key.pressed = true
	Input.parse_input_event(key)
	for i in range(30): await physics_frame
	key.pressed = false
	Input.parse_input_event(key)
	var travel: float = initial.distance_to(scene.player.position)
	var ok: bool = await shot("01-gameplay")
	scene.set_physics_process(false)
	scene.set_process(false)
	scene.camera_visibility.clear()
	scene.survival_hud.hide()
	var stories: Dictionary = {}
	for chunk in scene.presenter.presented.values():
		for child in chunk.get_children():
			if not child.has_meta("story_kind"): continue
			var kind: String = child.get_meta("story_kind")
			if not stories.has(kind) or child.global_position.distance_squared_to(scene.player.position)<stories[kind].global_position.distance_squared_to(scene.player.position): stories[kind]=child
	for kind in ["camp","evacuation","ransacked"]:
		if not stories.has(kind):
			ok = false
			continue
		var center: Vector3 = stories[kind].global_position+Vector3.UP*0.35
		scene.camera.size = 7.5
		scene.camera.position = center+(Vector3(-6,9,-7) if kind=="ransacked" else Vector3(6,8,7))
		scene.camera.look_at(center)
		# Resolve only foreground blockers using the existing production cutaway.
		scene.camera_visibility.step(scene.camera,center,scene.presenter.presented,1.0)
		ok = (await shot(kind)) and ok
	print("SCENE25_CAPTURE ",JSON.stringify({"captures":ok,"kinds":stories.keys(),"travel":travel,"hp":scene.health,"chunks":scene.presenter.presented.size()}))
	quit(0 if ok and travel>0.2 else 1)
