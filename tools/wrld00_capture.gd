extends SceneTree
func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var scene = preload("res://scenes/open_world_exploration.tscn").instantiate()
	root.add_child(scene)
	while scene.preparing:
		await process_frame
	scene.select_quality(2)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_D
	key.pressed = true
	Input.parse_input_event(key)
	scene.start_diagnostic()
	var start := Time.get_ticks_msec()
	while scene.capture.active:
		var phase := int((Time.get_ticks_msec()-start)/10000)%2
		var desired := KEY_D if phase==0 else KEY_A
		if key.physical_keycode!=desired:
			key.pressed = false
			Input.parse_input_event(key)
			key = InputEventKey.new()
			key.physical_keycode = desired
			key.pressed = true
			Input.parse_input_event(key)
		await process_frame
	print("WRLD_CAPTURE ",scene.capture.result)
	scene.queue_free()
	await process_frame
	quit()
