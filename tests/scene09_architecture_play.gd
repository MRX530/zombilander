extends SceneTree
const Assembly = preload("res://scripts/open_world/scale/scale_assembly.gd")
var output: String = ""
func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="): output = arg.trim_prefix("--output=")
	call_deferred("run")
func shot(label: String) -> bool:
	if output.is_empty(): return true
	for i in range(2): await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	return img!=null and not img.is_empty() and img.save_png(output.path_join(label+".png"))==OK
func run() -> void:
	root.size = Vector2i(960,540)
	if not output.is_empty(): DirAccess.make_dir_recursive_absolute(output)
	var scene = load("res://scenes/open_world_exploration.tscn").instantiate()
	root.add_child(scene)
	var start: int = Time.get_ticks_msec()
	while scene.preparing and Time.get_ticks_msec()-start<90000: await process_frame
	if scene.preparing:
		push_error("FAIL: warmup")
		quit(1)
		return
	scene.select_quality(2)
	var houses: Array = []
	for chunk in scene.presenter.presented.values():
		for child in chunk.get_children():
			if child is Assembly and child.kind=="house": houses.append(child)
	houses.sort_custom(func(a,b): return str(a.get_meta("building_id"))<str(b.get_meta("building_id")))
	var selected: Dictionary = {}
	for house in houses:
		var style: String = house.get_meta("residential_roof_style","")
		if not selected.has(style): selected[style] = house
	scene.set_physics_process(false)
	scene.set_process(false)
	scene.survival_hud.hide()
	var ok: bool = selected.size()>=3
	for style in selected:
		var house: Node3D = selected[style]
		house.set_world_detail(true)
		var center: Vector3 = house.global_position+Vector3.UP*1.8
		var front: Vector3 = house.global_basis.z
		var side: Vector3 = house.global_basis.x
		scene.camera.size = 18.0
		scene.camera.position = center+front*12+side*7+Vector3.UP*13
		scene.camera.look_at(center)
		ok = (await shot(style)) and ok
	print("SCENE09_PLAY ",JSON.stringify({"houses":houses.size(),"styles":selected.keys(),"captures":ok}))
	scene.queue_free()
	for i in range(12): await process_frame
	quit(0 if ok else 1)
