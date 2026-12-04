extends SceneTree
var output: String = "/tmp/scene17"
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
	while scene.preparing and Time.get_ticks_msec()-start<90000: await process_frame
	if scene.preparing:
		push_error("FAIL: warmup")
		quit(1)
		return
	scene.select_quality(2)
	scene.set_physics_process(false)
	scene.set_process(false)
	var inside_ok: bool = false
	var selected: String = ""
	var ids: Array = scene.humans.supplies.active.keys()
	ids.sort()
	for id in ids:
		var info: Dictionary = scene.humans.supplies.active[id]
		if info.interior_kind=="house" and info.architecture.paired and scene.survival.interiors.door(id)!="barred":
			selected = id
			break
	if not selected.is_empty():
		var point: Vector2 = scene.humans.supplies.active[selected].position
		var local: Vector2 = scene.presenter.origin.to_local(point)
		scene.player.position = Vector3(local.x,scene.presenter.field.height_at(point.x,point.y)+0.15,local.y)
		if scene.enter_interior(point):
			var room = scene.interior
			room.set_fixture("window_left","broken")
			room.set_fixture("window_right","barred")
			inside_ok = await shot("interior")
			print("INTERIOR_DIMENSIONS ",room.room_width," x ",room.room_depth," furniture=",room.furniture_count)
			scene.leave_interior()
	var ok: bool = inside_ok
	print("SCENE17_CAPTURE ",JSON.stringify({"interior":inside_ok,"chunks":scene.presenter.presented.size(),"health":scene.health}))
	quit(0 if ok else 1)
