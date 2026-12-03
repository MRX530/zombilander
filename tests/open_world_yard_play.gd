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
	for i in range(120): await physics_frame
	key(false)
	var travel: float = scene.player.position.distance_to(initial)
	var gameplay: bool = await shot("walk")
	scene.set_physics_process(false)
	scene.set_process(false)
	scene.survival_hud.hide()
	var park: Vector2 = scene.presenter.origin.to_local(Vector2(48,-12))
	var center := Vector3(park.x,scene.presenter.field.height_at(48,-12),park.y)
	scene.camera.size = 28.0
	scene.camera.position = center+Vector3(17,23,17)
	scene.camera.look_at(center)
	var park_ok: bool = await shot("park")
	var lot: Dictionary = {}
	var closest: float = INF
	for cell in scene.presenter.presented:
		for descriptor in scene.world.active[cell].buildings:
			if descriptor.kind!="house" or not descriptor.get("scale_v3",false) or not descriptor.yard.is_finite(): continue
			var distance: float = descriptor.position.distance_to(Vector2(-15,9))
			if distance<closest:
				closest = distance
				lot = descriptor
	if not lot.is_empty():
		var local: Vector2 = scene.presenter.origin.to_local(lot.yard)
		center = Vector3(local.x,scene.presenter.field.height_at(lot.yard.x,lot.yard.y),local.y)
		var behind: Vector2 = -lot.facing
		var side := Vector2(behind.y,-behind.x)
		scene.camera.size = 13.0
		scene.camera.position = center+Vector3(behind.x*10+side.x*8,16,behind.y*10+side.y*8)
		scene.camera.look_at(center)
		var yard_ok: bool = await shot("yard")
		print("YARD_VIEW ",lot.id," ",yard_ok)
	var house: Vector2 = scene.presenter.origin.to_local(Vector2(-15,9))
	center = Vector3(house.x,scene.presenter.field.height_at(-15,9),house.y)
	scene.camera.size = 27.0
	scene.camera.position = center+Vector3(17,23,17)
	scene.camera.look_at(center)
	var house_ok: bool = await shot("street")
	print("EXTERIOR_PLAY ",JSON.stringify({"travel_m":travel,"hp":scene.health,"dead":scene.dead,"chunks":scene.presenter.presented.size(),"captures":gameplay and park_ok and house_ok}))
	var ok: bool = gameplay and park_ok and house_ok and travel>1.0 and not scene.dead
	scene.queue_free()
	for i in range(12): await process_frame
	await create_timer(0.25).timeout
	quit(0 if ok else 1)
