extends SceneTree
## Fixed world, camera and clock; no save writes. Run with --output=<directory>.
const Conditions = preload("res://scripts/open_world/environment/ambient_conditions.gd")
var output: String = "/tmp/visual_review"
var scene: Node3D
var pilot: bool = false
var count: int = 0
var failures: int = 0
func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="): output = arg.trim_prefix("--output=")
		elif arg=="--pilot": pilot = true
	call_deferred("run")
func shot(label: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	print("VIEW_METRICS ",label," primitives=",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)," draw_calls=",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," zoom=",scene.camera.size)
	if img!=null and not img.is_empty() and img.save_png(output.path_join(label+".png"))==OK: count+=1
	else: failures+=1
func view(point: Vector2,zoom: float,offset: Vector3 = Vector3(13,15.5,13)) -> void:
	var local: Vector2 = scene.presenter.origin.to_local(point)
	var center := Vector3(local.x,scene.presenter.field.height_at(point.x,point.y)+0.15,local.y)
	scene.camera.size = 18.5
	scene.camera.position = center+Vector3(13,15.5,13)
	scene.camera.look_at(center+Vector3.UP*0.5)
func run() -> void:
	root.size = Vector2i(960,540)
	DirAccess.make_dir_recursive_absolute(output)
	scene = load("res://scenes/open_world_exploration.tscn").instantiate()
	scene.world_seed = 194
	root.add_child(scene)
	var start: int = Time.get_ticks_msec()
	while scene.preparing and Time.get_ticks_msec()-start<120000: await process_frame
	if scene.preparing: push_error("FAIL warmup"); quit(1); return
	scene.select_quality(2)
	scene.set_process(false)
	scene.set_physics_process(false)
	scene.global_sim.clock.seconds = 200
	scene.hud_clock = 1.0
	scene.update_view(false)
	view(Vector2(-8,19) if pilot else Vector2(16,16),18.5,Vector3(13,15.5,-13) if pilot else Vector3(13,15.5,13))
	await shot("01-crossing")
	scene.survival_hud.hide()
	view(Vector2(-9,21),21.0,Vector3(13,15.5,-13)) if pilot else view(Vector2(-10,16),19.0)
	await shot("02-street")
	var selected: String = ""
	var ids: Array = scene.humans.supplies.active.keys()
	ids.sort()
	for id in ids:
		var info: Dictionary = scene.humans.supplies.active[id]
		if pilot and id!="building:-1:0:3": continue
		if info.interior_kind=="house" and info.architecture.paired and scene.survival.interiors.door(id)!="barred": selected=id; break
	if not selected.is_empty():
		var info: Dictionary = scene.humans.supplies.active[selected]
		view(info.position,14.0,Vector3(13,15.5,-13) if pilot else Vector3(13,15.5,13))
		await shot("03-house")
	else: failures+=1
	view(Vector2(-13,26),5.8,Vector3(-4.6,7.0,4.6)) if pilot else view(Vector2(26,6),4.8,Vector3(-4.6,7.0,4.6))
	await shot("04-vegetation")
	view(Vector2(-10,24),38.0,Vector3(13,15.5,-13)) if pilot else view(Vector2(16,16),38.0)
	await shot("05-wide")
	scene.survival_hud.show()
	scene.global_sim.clock.seconds = 650
	scene.hud_clock = 1.0
	scene.update_view(false)
	view(Vector2(-8,19) if pilot else Vector2(16,16),18.5,Vector3(13,15.5,-13) if pilot else Vector3(13,15.5,13))
	await shot("06-night")
	if not selected.is_empty():
		var point: Vector2 = scene.humans.supplies.active[selected].position
		var local: Vector2 = scene.presenter.origin.to_local(point)
		scene.player.position = Vector3(local.x,scene.presenter.field.height_at(point.x,point.y)+0.15,local.y)
		if scene.enter_interior(point):
			scene.camera.size = 18.5
			scene.camera.position = scene.player.position+Vector3(13,15.5,13)
			scene.camera.look_at(scene.player.position+Vector3.UP*0.5)
			await shot("07-interior")
		else: failures+=1
	print("VISUAL_REVIEW ",JSON.stringify({"seed":scene.world_seed,"captures":count,"failures":failures,"chunks":scene.presenter.presented.size(),"hour":scene.global_sim.clock.hour(),"house":selected}))
	scene.queue_free()
	for i in range(6): await process_frame
	quit(0 if failures==0 and count==7 else 1)
