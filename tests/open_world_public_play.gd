extends SceneTree
var output: String = "/tmp/public-play"
func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="): output = arg.trim_prefix("--output=")
	call_deferred("run")
func shot(label: String) -> bool:
	for i in range(2): await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	return img!=null and not img.is_empty() and img.save_png(output.path_join(label+".png"))==OK
func key(down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_D
	event.pressed = down
	Input.parse_input_event(event)
func run() -> void:
	root.size = Vector2i(960,540)
	DirAccess.make_dir_recursive_absolute(output)
	var scene = load("res://scenes/open_world_exploration.tscn").instantiate()
	root.add_child(scene)
	var started: int = Time.get_ticks_msec()
	while scene.preparing and Time.get_ticks_msec()-started<90000: await process_frame
	if scene.preparing:
		push_error("FAIL: warmup")
		quit(1)
		return
	scene.select_quality(2)
	var initial: Vector3 = scene.player.position
	key(true)
	for i in range(90): await physics_frame
	key(false)
	var travel: float = scene.player.position.distance_to(initial)
	var ok: bool = await shot("walk")
	scene.set_physics_process(false)
	scene.set_process(false)
	scene.survival_hud.hide()
	var captured: Dictionary = {}
	for cell in scene.presenter.presented:
		for lot in scene.world.active[cell].buildings:
			if lot.kind not in ["shop","church"] or captured.has(lot.kind): continue
			var p: Vector2 = scene.presenter.origin.to_local(lot.position)
			var center := Vector3(p.x,lot.floor_y+lot.height*0.35,p.y)
			var front: Vector2 = lot.facing
			var side := Vector2(front.y,-front.x)
			var distance: float = 13.0 if lot.kind=="shop" else 25.0
			scene.camera.size = 13.0 if lot.kind=="shop" else 25.0
			scene.camera.position = center+Vector3(front.x*distance+side.x*distance*0.55,distance*0.75,front.y*distance+side.y*distance*0.55)
			scene.camera.look_at(center)
			captured[lot.kind] = await shot(lot.kind)
			print("PUBLIC_VIEW ",lot.kind," ",lot.id," ",captured[lot.kind])
	ok = ok and captured.get("shop",false) and captured.get("church",false) and travel>1.0 and not scene.dead
	print("PUBLIC_PLAY ",JSON.stringify({"travel_m":travel,"hp":scene.health,"captured":captured,"ok":ok}))
	scene.queue_free()
	for i in range(12): await process_frame
	await create_timer(0.25).timeout
	quit(0 if ok else 1)
