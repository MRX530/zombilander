extends SceneTree
var scene: Node3D
var pressed: int = 0
var folder: String = "res://build/evidence/int19"
func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="): folder = arg.trim_prefix("--output=")
	run.call_deferred()

func key(code: int) -> void:
	if pressed==code: return
	if pressed!=0:
		var release := InputEventKey.new()
		release.physical_keycode = pressed
		release.pressed = false
		Input.parse_input_event(release)
	pressed = code
	if code!=0:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.pressed = true
		Input.parse_input_event(event)

func shot(name_value: String) -> bool:
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	return image!=null and not image.is_empty() and image.save_png(folder.path_join(name_value+".png"))==OK

func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	root.size = Vector2i(1280,720)
	scene = load("res://scenes/open_world_exploration.tscn").instantiate()
	root.add_child(scene)
	var started: int = Time.get_ticks_msec()
	while scene.preparing and Time.get_ticks_msec()-started<90000: await process_frame
	if scene.preparing:
		push_error("FAIL: INT19 warmup timeout")
		quit(1)
		return
	var warmup: int = Time.get_ticks_msec()-started
	scene.select_quality(2)
	var initial: bool = await shot("00-start")
	scene.start_diagnostic()
	started = Time.get_ticks_msec()
	var middle: bool = false
	var captured: bool = false
	while scene.capture.active and Time.get_ticks_msec()-started<40000:
		var elapsed: int = Time.get_ticks_msec()-started
		key(KEY_D if elapsed<10000 or elapsed>=20000 else KEY_A)
		if elapsed>=15000 and not captured:
			captured = true
			middle = await shot("01-walk")
		await process_frame
	key(0)
	var final_shot: bool = await shot("02-end")
	var result = JSON.parse_string(scene.capture.result)
	if not result is Dictionary:
		push_error("FAIL: INT19 diagnostic did not complete")
		quit(1)
		return
	result["warmup_ms"] = warmup
	result["dead"] = scene.dead
	result["focus_lost"] = scene.focus_lost
	var file := FileAccess.open(folder.path_join("performance.json"),FileAccess.WRITE)
	if file==null:
		quit(1)
		return
	file.store_string(JSON.stringify(result,"  "))
	file.close()
	print("INT19_CAPTURE ",JSON.stringify(result))
	var moved: bool = false
	for sample in result.get("samples_1s",[]):
		if float(sample.get("travel_m",0))>5.0: moved = true
	if not moved: push_error("FAIL: INT19 walk did not move")
	scene.queue_free()
	await process_frame
	quit(0 if initial and middle and final_shot and moved else 1)
