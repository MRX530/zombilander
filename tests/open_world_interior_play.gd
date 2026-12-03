extends SceneTree
var output: String = ""
var failures: int = 0
func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="): output = arg.trim_prefix("--output=")
	call_deferred("run")
func check(ok: bool,label: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: "+label)
func shot(label: String) -> void:
	if DisplayServer.get_name()=="headless" or output.is_empty(): return
	for i in range(2): await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	check(img!=null and not img.is_empty() and img.save_png(output.path_join(label+".png"))==OK,"capture "+label)
func key(code: int,down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.pressed = down
	Input.parse_input_event(e)
func run() -> void:
	root.size = Vector2i(960,540)
	if not output.is_empty(): DirAccess.make_dir_recursive_absolute(output)
	var scene = load("res://scenes/open_world_exploration.tscn").instantiate()
	root.add_child(scene)
	var started: int = Time.get_ticks_msec()
	while scene.preparing and Time.get_ticks_msec()-started<90000: await process_frame
	if scene.preparing:
		push_error("FAIL: warmup timeout")
		quit(1)
		return
	scene.select_quality(2)
	key(KEY_D,true)
	for i in range(60): await physics_frame
	key(KEY_D,false)
	scene.set_physics_process(false)
	var selected: String = ""
	var ids: Array = scene.humans.supplies.active.keys()
	ids.sort()
	for id in ids:
		var info: Dictionary = scene.humans.supplies.active[id]
		if info.interior_kind=="house" and info.architecture.width>=6.0 and info.architecture.depth>=6.0 and info.architecture.paired and scene.survival.interiors.door(id)!="barred":
			selected = id
			break
	if selected.is_empty():
		push_error("FAIL: no eligible house")
		quit(1)
		return
	# Position at a real entrance for the reproducible probe.
	var point: Vector2 = scene.humans.supplies.active[selected].position
	var local: Vector2 = scene.presenter.origin.to_local(point)
	scene.player.position = Vector3(local.x,scene.presenter.field.height_at(point.x,point.y)+0.15,local.y)
	if not scene.enter_interior(point):
		push_error("FAIL: enter house")
		quit(1)
		return
	var room = scene.interior
	var saved_seconds: int = scene.global_sim.clock.seconds
	scene.global_sim.clock.seconds = 200
	scene.refresh_interior_light()
	var day: float = room.atmosphere.fill.light_energy
	await shot("day")
	scene.global_sim.clock.seconds = 800
	scene.refresh_interior_light()
	var night: float = room.atmosphere.fill.light_energy
	await shot("night")
	check(day>night,"day/night contrast")
	scene.global_sim.clock.seconds = saved_seconds
	scene.refresh_interior_light()
	var previous: Vector3 = scene.player.position
	scene.set_physics_process(true)
	key(KEY_W,true)
	for i in range(30): await physics_frame
	key(KEY_W,false)
	var travel: float = scene.player.position.distance_to(previous)
	check(is_instance_valid(scene.interior) and travel>0.1,"actual interior movement")
	await shot("walk")
	scene.set_physics_process(false)
	var floor_id: int = room.get_instance_id()
	scene.leave_interior()
	await process_frame
	check(not is_instance_valid(scene.interior) and not is_instance_id_valid(floor_id),"exit releases room")
	check(not scene.dead,"survived interior walk")
	print("INTERIOR_PLAY ",JSON.stringify({"site":selected,"day_fill":day,"night_fill":night,"travel_m":travel,"hp":scene.health,"failures":failures}))
	scene.queue_free()
	for i in range(12): await process_frame
	if DisplayServer.get_name()!="headless": await create_timer(0.25).timeout
	quit(0 if failures==0 else 1)
