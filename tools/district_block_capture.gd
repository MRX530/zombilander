extends SceneTree
const World=preload("res://scripts/open_world/chunk_world.gd")
const Layout=preload("res://scripts/open_world/generation/settlement_layout.gd")
const District=preload("res://scripts/open_world/generation/district_blocks.gd")
var output:String="/tmp/district-review"
func _initialize()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):output=arg.trim_prefix("--output=")
	call_deferred("run")
func fail(reason:String)->void:
	push_error("FAIL: "+reason)
	quit(1)
func run()->void:
	root.size=Vector2i(960,540)
	DirAccess.make_dir_recursive_absolute(output)
	var world:=World.new(194,1,64,World.Profile.TOWN_ID)
	var layout:=Layout.new(194,world.profile)
	var chosen:Dictionary={}
	for radius in range(9):
		if not chosen.is_empty():break
		for x in range(-radius,radius+1):
			if not chosen.is_empty():break
			for z in range(-radius,radius+1):
				if maxi(absi(x),absi(z))!=radius:continue
				var plan:Dictionary=District.plan(layout,Vector2i(x,z))
				if not plan.is_empty():chosen=plan;break
	if chosen.is_empty():fail("no district generated");return
	var scene:Node3D=load("res://scenes/open_world_exploration.tscn").instantiate()
	scene.world_seed=194
	root.add_child(scene)
	var started:int=Time.get_ticks_msec()
	while scene.preparing and Time.get_ticks_msec()-started<120000:await process_frame
	if scene.preparing:fail("warmup");return
	scene.select_quality(2)
	scene.set_process(false)
	scene.set_physics_process(false)
	scene.presenter.prediction.enabled=false
	var street:Dictionary=chosen.street
	var focus:Vector2=street.rect.get_center()
	for i in range(80):
		scene.presenter.sync_at(focus,25)
		if scene.presenter.presented.size()==scene.presenter.world.expected_chunks(focus):break
		await process_frame
	var visible_count:int=0
	for lot in chosen.lots:
		if scene.presenter.shared_nodes.has(lot.id):visible_count+=1
	if visible_count!=chosen.lots.size():fail("district shells missing");return
	var local:Vector2=scene.presenter.origin.to_local(focus)
	scene.player.position=Vector3(local.x,scene.presenter.surface_height_at(focus)+0.15,local.y)
	scene.global_sim.clock.seconds=200
	scene.hud_clock=1.0
	scene.update_view(false)
	scene.camera_visibility.clear()
	scene.camera.position=scene.player.position+Vector3(13,15.5,13)
	scene.camera.look_at(scene.player.position+Vector3.UP*0.5)
	scene.camera.size=18.5
	scene.camera_visibility.step(scene.camera,scene.player.position,scene.presenter.presented,1.0)
	for i in range(5):await process_frame
	await RenderingServer.frame_post_draw
	var image:Image=root.get_texture().get_image()
	if image==null or image.is_empty() or image.save_png(output.path_join("gameplay.png"))!=OK:fail("gameplay screenshot");return
	scene.camera_visibility.clear()
	var point:Vector3=scene.player.position
	scene.camera.position=point+Vector3(38,60,38)
	scene.camera.look_at(point)
	scene.camera.size=72.0
	for i in range(5):await process_frame
	await RenderingServer.frame_post_draw
	var overview:Image=root.get_texture().get_image()
	if overview==null or overview.is_empty() or overview.save_png(output.path_join("overview.png"))!=OK:fail("overview screenshot");return
	print("C7_DISTRICT_CAPTURE ",street.id," buildings=",visible_count)
	scene.queue_free()
	for i in range(6):await process_frame
	quit(0)
