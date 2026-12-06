extends SceneTree
const World=preload("res://scripts/open_world/chunk_world.gd")
const Layout=preload("res://scripts/open_world/generation/settlement_layout.gd")
const Urban=preload("res://scripts/open_world/generation/urban_blocks.gd")
var output:String="/tmp/urban-review"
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
				for lot in Urban.drafts(layout,Vector2i(x,z)):
					if Urban.accepts(layout,lot):chosen=lot;break
				if not chosen.is_empty():break
	if chosen.is_empty():fail("no natural road-front building");return
	var scene:Node3D=load("res://scenes/open_world_exploration.tscn").instantiate()
	scene.world_seed=194
	root.add_child(scene)
	var started:int=Time.get_ticks_msec()
	while scene.preparing and Time.get_ticks_msec()-started<120000:await process_frame
	if scene.preparing:fail("world warmup");return
	scene.select_quality(2)
	scene.set_process(false)
	scene.set_physics_process(false)
	scene.presenter.prediction.enabled=false
	var focus:Vector2=(chosen.urban_door+chosen.urban_curb)*0.5
	for i in range(80):
		scene.presenter.sync_at(focus,25)
		if scene.presenter.shared_nodes.has(chosen.id):break
		await process_frame
	if not scene.presenter.shared_nodes.has(chosen.id):fail("actual shell absent");return
	var shell:Node3D=scene.presenter.shared_nodes[chosen.id]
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
	var img:Image=root.get_texture().get_image()
	if img==null or img.is_empty() or img.save_png(output.path_join("road-front-gameplay.png"))!=OK:fail("gameplay capture");return
	scene.camera_visibility.clear()
	var center:Vector2=scene.presenter.origin.to_local(chosen.parcel_rect.merge(chosen.urban_access).get_center())
	var point:=Vector3(center.x,chosen.floor_y,center.y)
	scene.camera.position=point+Vector3(28,38,28)
	scene.camera.look_at(point)
	scene.camera.size=42.0
	for i in range(5):await process_frame
	await RenderingServer.frame_post_draw
	var overview:Image=root.get_texture().get_image()
	if not shell.is_visible_in_tree() or overview==null or overview.is_empty() or overview.save_png(output.path_join("road-front-overview.png"))!=OK:fail("overview capture");return
	print("C7_URBAN_CAPTURE ",chosen.id," block=",chosen.urban_block," chunks=",chosen.occupied_cells)
	scene.queue_free()
	for i in range(6):await process_frame
	quit(0)
