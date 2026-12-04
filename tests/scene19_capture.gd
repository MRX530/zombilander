extends SceneTree
var output: String = "/tmp/scene19"
func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="): output = arg.trim_prefix("--output=")
	call_deferred("run")
func shot(label: String) -> bool:
	await process_frame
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
	var event := InputEventKey.new()
	event.physical_keycode = KEY_D
	event.pressed = true
	Input.parse_input_event(event)
	for i in range(30): await physics_frame
	event.pressed = false
	Input.parse_input_event(event)
	var travel: float = scene.player.position.distance_to(initial)
	var gameplay: bool = await shot("gameplay")
	scene.set_physics_process(false)
	scene.set_process(false)
	scene.camera_visibility.clear()
	var candidates: Array[Node3D] = []
	for chunk in scene.presenter.presented.values():
		for child in chunk.get_children():
			if child.has_meta("art_tree"): candidates.append(child)
	candidates.sort_custom(func(a,b): return a.global_position.distance_squared_to(scene.player.position)<b.global_position.distance_squared_to(scene.player.position))
	var selected: Node3D
	for tree in candidates:
		var p: Vector3 = tree.global_position-Vector3(1.65,0,1.65)
		var world: Vector2 = scene.presenter.origin.to_world(Vector2(p.x,p.z))
		if scene.zombies.routes.blocked_point(world): continue
		p.y = scene.presenter.field.height_at(world.x,world.y)+0.15
		scene.player.position = p
		scene.camera.position = p+Vector3(13,15.5,13)
		scene.camera.look_at(p+Vector3.UP*0.5)
		if scene.camera_visibility.blocks(tree.get_aabb(),tree.global_transform,p+Vector3.UP*0.85+scene.camera.global_basis.z*25,p+Vector3.UP*0.85):
			selected = tree
			break
	var before: bool = false
	var after: bool = false
	var restored: bool = false
	if selected!=null:
		scene.camera.size = 12.0
		before = await shot("before")
		scene.camera_visibility.step(scene.camera,scene.player.position,scene.presenter.presented,1.0)
		after = not selected.visible and await shot("after")
		scene.camera_visibility.clear()
		restored = selected.visible
	print("SCENE19_CAPTURE ",JSON.stringify({"gameplay":gameplay,"before":before,"after":after,"restored":restored,"travel_m":travel,"hp":scene.health,"chunks":scene.presenter.presented.size()}))
	quit(0 if gameplay and before and after and restored and travel>0.2 else 1)
