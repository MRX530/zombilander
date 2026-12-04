extends SceneTree
var output: String = "/tmp/grass-natural"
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
	while scene.preparing and Time.get_ticks_msec()-start<180000: await process_frame
	if scene.preparing:
		push_error("FAIL: warmup")
		quit(1)
		return
	scene.select_quality(2)
	var ok: bool = await shot("01-gameplay")
	scene.set_physics_process(false)
	scene.set_process(false)
	scene.survival_hud.hide()
	scene.camera.size = 8.8
	var focus: Vector3 = scene.player.position + Vector3(7.0,0.0,-7.0)
	scene.camera.position = focus + Vector3(-4.6,7.0,4.6)
	scene.camera.look_at(focus)
	ok = (await shot("02-grass-close")) and ok
	# Inspect an actual patch of ground vegetation from a closer camera.
	var selected := Vector3.INF
	var best: float = INF
	for chunk in scene.presenter.presented.values():
		if int(chunk.get_meta("lod",2))!=0: continue
		for record in chunk.get_meta("cover_data",{}).get("grass",[]):
			if record.get("roadside",false): continue
			var local: Vector2 = scene.presenter.origin.to_local(record.position)
			var point := Vector3(local.x,record.ground,local.y)
			var dist: float = point.distance_squared_to(focus+Vector3(3,0,-3))
			if dist<best:
				best = dist
				selected = point
	if selected.is_finite():
		scene.camera.size = 4.4
		scene.camera.position = selected+Vector3(-3.0,4.2,3.0)
		scene.camera.look_at(selected)
		ok = (await shot("03-grass-detail")) and ok
	else: ok = false
	print("GRASS_FIX_CAPTURE ", JSON.stringify({"captures":ok,"chunks":scene.presenter.presented.size(),"hp":scene.health}))
	quit(0 if ok else 1)
