extends SceneTree
var target: String
var scene: Node3D
var pressed: Array[int] = []

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--town-capture="): target = arg.trim_prefix("--town-capture=")
	run.call_deferred()

func keys(wanted: Array[int]) -> void:
	for key in pressed:
		if key not in wanted: send_key(key,false)
	for key in wanted:
		if key not in pressed: send_key(key,true)
	pressed = wanted

func send_key(key: int,down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = down
	Input.parse_input_event(event)

func take(name_value: String) -> void:
	if target.is_empty(): return
	scene.survival_hud.diagnostic_banner.hide()
	await RenderingServer.frame_post_draw
	var result := root.get_texture().get_image().save_png(target.path_join(name_value+".png"))
	if result!=OK: push_error("Failed: "+name_value)

func run() -> void:
	scene = preload("res://scenes/open_world_exploration.tscn").instantiate()
	root.add_child(scene)
	while scene.preparing: await process_frame
	scene.select_quality(2)
	scene.set_physics_process(false)
	var view_center := Vector3(41,0,13)
	scene.camera.size = 56.0
	scene.camera.position = view_center+Vector3(43,61,43)
	scene.camera.look_at(view_center)
	scene.survival_hud.hide()
	await process_frame
	await take("las-palmas-aerea")
	scene.survival_hud.show()
	scene.camera.size = scene.EXTERIOR_CAMERA_SIZE
	scene.set_physics_process(true)
	await physics_frame
	scene.start_diagnostic()
	var start := Time.get_ticks_msec()
	var street := false
	var park := false
	while scene.capture.active:
		var elapsed := float(Time.get_ticks_msec()-start)/1000.0
		if elapsed<10.0: keys([KEY_D,KEY_S])
		elif elapsed<18.1: keys([KEY_D,KEY_W])
		else: keys([KEY_A,KEY_S])
		if not street and elapsed>=5.0:
			street = true
			await take("las-palmas-calle")
		if not park and elapsed>=17.1:
			park = true
			await take("las-palmas-parque")
		await process_frame
	keys([])
	await take("las-palmas-iglesia")
	print("TOWN_CAPTURE ",scene.capture.result)
	print("TOWN_STATUS dead=",scene.dead," focus_lost=",scene.focus_lost," park=",park)
	quit()
