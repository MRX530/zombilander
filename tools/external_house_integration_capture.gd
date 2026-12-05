extends SceneTree
const World=preload("res://scripts/open_world/chunk_world.gd")
const Probe=preload("res://tools/external_site_probe.gd")
var output:String="/tmp/c1-integration"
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
	var probe:=World.new(194,1,64,World.Profile.TOWN_ID)
	var chosen:Dictionary={}
	var target:String="vinish_boarded_house"
	var campus:bool=false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--asset="):target=arg.trim_prefix("--asset=")
		if arg=="--campus":campus=true
	chosen=Probe.find(probe,target,campus)
	if chosen.is_empty():fail("no generated external house");return
	var scene:Node3D=load("res://scenes/open_world_exploration.tscn").instantiate()
	scene.world_seed=194
	root.add_child(scene)
	var start:int=Time.get_ticks_msec()
	while scene.preparing and Time.get_ticks_msec()-start<120000:await process_frame
	if scene.preparing:fail("warmup");return
	scene.select_quality(2)
	scene.set_process(false)
	scene.set_physics_process(false)
	scene.presenter.prediction.enabled=false
	var view:Vector2=chosen.position+chosen.footprint*0.5+Vector2(1.2,1.2)
	if campus:view=chosen.campus_hub
	for i in range(80):
		scene.presenter.sync_at(view,25)
		if scene.presenter.presented.has(chosen.cell):
			if not campus or scene.presenter.presented.has(chosen.campus_cells[0]) and scene.presenter.presented.has(chosen.campus_cells[1]):break
		await process_frame
	var chunk:Node3D=scene.presenter.presented.get(chosen.cell)
	if chunk==null:fail("chunk not presented");return
	var house:Node3D
	for child in chunk.get_children():
		if child.get_meta("building_id","")==chosen.id:house=child;break
	if not is_instance_valid(house) or not house.has_node("ExternalHouse"):fail("natural asset absent");return
	var local:Vector2=scene.presenter.origin.to_local(view)
	scene.player.position=Vector3(local.x,scene.presenter.field.height_at(view.x,view.y)+0.15,local.y)
	for phase in ["day","night"]:
		scene.global_sim.clock.seconds=200 if phase=="day" else 650
		scene.hud_clock=1.0
		scene.update_view(false)
		scene.camera_visibility.clear()
		scene.camera.position=scene.player.position+Vector3(13,15.5,13)
		scene.camera.look_at(scene.player.position+Vector3.UP*0.5)
		scene.camera.size=18.5
		scene.camera_visibility.step(scene.camera,scene.player.position,scene.presenter.presented,1.0)
		for frame in range(5):await process_frame
		await RenderingServer.frame_post_draw
		var img:Image=root.get_texture().get_image()
		if not house.is_visible_in_tree() or img==null or img.is_empty() or img.save_png(output.path_join(phase+".png"))!=OK:fail("capture "+phase);return
		print("C1_NATURAL_CAPTURE ",phase," ",chosen.id," ",chosen.position)
		if campus:
			var center:Vector2=scene.presenter.origin.to_local(chosen.campus_bounds.get_center())
			var focus:=Vector3(center.x,chosen.floor_y,center.y)
			scene.camera_visibility.clear()
			scene.camera.position=focus+Vector3(45,58,45)
			scene.camera.look_at(focus)
			scene.camera.size=70.0
			for frame in range(5):await process_frame
			await RenderingServer.frame_post_draw
			var overview:Image=root.get_texture().get_image()
			if overview==null or overview.is_empty() or overview.save_png(output.path_join(phase+"-overview.png"))!=OK:fail("campus overview");return
	scene.queue_free()
	for frame in range(6):await process_frame
	quit(0)
