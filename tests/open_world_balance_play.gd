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
func key(code: int,down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.pressed = down
	Input.parse_input_event(e)
func shot(label: String) -> void:
	if output.is_empty() or DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	check(img!=null and not img.is_empty() and img.save_png(output.path_join(label+".png"))==OK,"capture "+label)
func run() -> void:
	root.size = Vector2i(640,360)
	if not output.is_empty(): DirAccess.make_dir_recursive_absolute(output)
	var scene = load("res://scenes/open_world_exploration.tscn").instantiate()
	root.add_child(scene)
	var start: int = Time.get_ticks_msec()
	while scene.preparing and Time.get_ticks_msec()-start<90000: await process_frame
	if scene.preparing:
		push_error("FAIL: warmup timeout")
		quit(1)
		return
	scene.select_quality(2)
	var before: Vector3 = scene.player.position
	key(KEY_D,true)
	for i in range(120): await physics_frame
	key(KEY_D,false)
	var travel: float = scene.player.position.distance_to(before)
	check(travel>3.0 and not scene.dead,"real movement in autonomous world")
	await shot("walk")
	# Controlled needs fixture, not a claim of a naturally elapsed day.
	var needs = scene.survival.needs
	var inventory = scene.survival.inventory
	needs.hunger = 80.0
	needs.thirst = 80.0
	var food: int = inventory.count("food")
	var water: int = inventory.count("water")
	for i in range(12): await physics_frame
	await shot("before-supplies")
	key(KEY_1,true)
	await process_frame
	key(KEY_1,false)
	for i in range(12): await physics_frame
	key(KEY_2,true)
	await process_frame
	key(KEY_2,false)
	for i in range(12): await physics_frame
	check(inventory.count("food")==food-1 and inventory.count("water")==water-1,"real keyboard consumption uses exactly one unit each")
	check(needs.hunger<36.0 and needs.thirst<31.0,"needs decrease after eating and drinking")
	await shot("after-supplies")
	print("BALANCE_PLAY ",JSON.stringify({"travel_m":travel,"hp":scene.health,"hunger":needs.hunger,"thirst":needs.thirst,"food_spent":food-inventory.count("food"),"water_spent":water-inventory.count("water"),"active_humans":scene.humans.active.size(),"failures":failures}))
	scene.queue_free()
	for i in range(12): await process_frame
	if DisplayServer.get_name()!="headless": await create_timer(0.25).timeout
	quit(0 if failures==0 else 1)
