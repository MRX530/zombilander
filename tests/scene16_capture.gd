extends SceneTree
const Roadside = preload("res://scripts/open_world/terrain/roadside_visual.gd")
var output: String = "/tmp/scene16"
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
	var spawn_ok: bool = await shot("01-spawn")
	scene.set_physics_process(false)
	scene.set_process(false)
	var cars: Array[Node3D] = []
	for chunk in scene.presenter.presented.values():
		for child in chunk.get_children():
			if child is Roadside and child.has_meta("vehicle_source") and not String(child.get_meta("vehicle_source")).begins_with("apocalypse/"):
				cars.append(child)
	cars.sort_custom(func(a,b): return a.global_position.distance_squared_to(scene.player.global_position)<b.global_position.distance_squared_to(scene.player.global_position))
	var car_ok: bool = false
	if not cars.is_empty():
		var car: Node3D = cars[0]
		car.set_detail(0)
		var center: Vector3 = car.global_position+Vector3.UP*0.65
		scene.camera.size = 10.0
		scene.camera.position = center+Vector3(7,8,8)
		scene.camera.look_at(center)
		car_ok = await shot("02-vehicle")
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
			inside_ok = await shot("03-interior")
			scene.leave_interior()
	var ok: bool = spawn_ok and car_ok and inside_ok
	print("SCENE16_CAPTURE ",JSON.stringify({"spawn":spawn_ok,"vehicle":car_ok,"interior":inside_ok,"alternate_vehicles":cars.size(),"chunks":scene.presenter.presented.size(),"health":scene.health}))
	quit(0 if ok else 1)
