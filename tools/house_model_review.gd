extends SceneTree
const HouseModel = preload("res://scripts/open_world/terrain/house_model.gd")
var output: String = "/tmp/house_review"
var before: bool = false
var scene: Node3D
var failures: int = 0
func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="): output = arg.trim_prefix("--output=")
		elif arg=="--before": before = true
	call_deferred("run")
func shot(label: String) -> void:
	for i in range(3): await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	if image==null or image.is_empty() or image.save_png(output.path_join(label+".png"))!=OK: failures+=1
	print("HOUSE_VIEW ",label," ",JSON.stringify({"primitives":Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),"draw_calls":Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),"zoom":scene.camera.size,"offset":str(scene.camera.position-scene.player.position)}))
func look() -> void:
	scene.camera.position=scene.player.position+Vector3(13,15.5,13)
	scene.camera.look_at(scene.player.position+Vector3.UP*0.5)
	scene.camera.size=18.5
func run() -> void:
	root.size=Vector2i(960,540)
	DirAccess.make_dir_recursive_absolute(output)
	HouseModel.preview_enabled=not before
	scene=load("res://scenes/open_world_exploration.tscn").instantiate()
	scene.world_seed=194
	root.add_child(scene)
	var start: int=Time.get_ticks_msec()
	while scene.preparing and Time.get_ticks_msec()-start<120000: await process_frame
	if scene.preparing: push_error("FAIL warmup"); quit(1); return
	scene.select_quality(2)
	scene.set_process(false)
	scene.set_physics_process(false)
	# Fixed safe review location in the rear yard. Same actual camera offset,
	# world seed, player and clock in both versions; no alternate angle used.
	var point:=Vector2(-3.0,29.1)
	var p: Vector2=scene.presenter.origin.to_local(point)
	scene.player.position=Vector3(p.x,scene.presenter.field.height_at(point.x,point.y)+0.15,p.y)
	scene.camera_visibility.clear()
	scene.global_sim.clock.seconds=200
	scene.hud_clock=1.0
	scene.update_view(false)
	look()
	scene.camera_visibility.step(scene.camera,scene.player.position,scene.presenter.presented,1.0)
	await shot("01-day")
	scene.global_sim.clock.seconds=650
	scene.hud_clock=1.0
	scene.update_view(false)
	look()
	await shot("02-night")
	# Support view only: same angle, tighter crop. Not used for evaluation.
	scene.global_sim.clock.seconds=200
	scene.hud_clock=1.0
	scene.update_view(false)
	scene.survival_hud.hide()
	var local: Vector2=scene.presenter.origin.to_local(Vector2(-7.99,25.41))
	var center:=Vector3(local.x,0.5,local.y)
	scene.camera.position=center+Vector3(13,15.5,13)
	scene.camera.look_at(center+Vector3.UP*0.5)
	scene.camera.size=9.5
	await shot("03-detail-support")
	# Production camera at a second safe point, for the requested property image.
	scene.survival_hud.show()
	var approach := Vector2(-4.1,25.0)
	var at: Vector2 = scene.presenter.origin.to_local(approach)
	scene.player.position = Vector3(at.x,scene.presenter.field.height_at(approach.x,approach.y)+0.15,at.y)
	look()
	scene.camera_visibility.clear()
	scene.camera_visibility.step(scene.camera,scene.player.position,scene.presenter.presented,1.0)
	await shot("04-property")
	# Additional verification: real player standing under the gallery.
	var home: Node3D
	for candidate in scene.presenter.presented[Vector2i(-1,0)].get_children():
		if candidate.get_meta("building_id","")==HouseModel.SITE: home=candidate;break
	if is_instance_valid(home) and home.has_node("CasaModelo/PropertyAbandonment"):
		var detail: Node3D=home.get_node("CasaModelo/PropertyAbandonment")
		var under: Vector3=home.to_global(Vector3(-3.64,0,0.52))
		var world_at: Vector2=scene.presenter.origin.to_world(Vector2(under.x,under.z))
		scene.player.position=Vector3(under.x,scene.presenter.field.height_at(world_at.x,world_at.y)+.15,under.z)
		look()
		scene.camera_visibility.clear()
		scene.camera_visibility.step(scene.camera,scene.player.position,scene.presenter.presented,1.0)
		detail.set_gallery_actor(scene.player.global_position)
		if not detail.faded: failures+=1
		await shot("05-under-gallery")
	print("HOUSE_REVIEW ",JSON.stringify({"before":before,"failures":failures,"chunks":scene.presenter.presented.size(),"hp":scene.health}))
	scene.queue_free()
	for i in range(6): await process_frame
	quit(0 if failures==0 else 1)
