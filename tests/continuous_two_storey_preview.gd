extends SceneTree
const Candidate=preload("res://scripts/open_world/terrain/house_two_storey_preview.gd")
var output: String=""
var failures: int=0
var checks: int=0
func _initialize():
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="): output=arg.trim_prefix("--output=")
	call_deferred("run")
func check(ok: bool,label: String):
	checks+=1
	print("CHECK ","PASS " if ok else "FAIL ",label)
	if not ok: failures+=1;push_error("FAIL: "+label)
func run():
	root.size=Vector2i(960,540)
	check(Candidate.enabled,"authored house enabled by default in integrated world")
	var scene=load("res://scenes/open_world_exploration.tscn").instantiate()
	scene.world_seed=194
	root.add_child(scene)
	var start: int=Time.get_ticks_msec()
	while scene.preparing and Time.get_ticks_msec()-start<120000: await process_frame
	if scene.preparing: push_error("FAIL warmup");quit(1);return
	scene.set_process(false)
	scene.set_physics_process(false)
	scene.select_quality(2)
	var data: Dictionary=scene.world.generate(Candidate.TARGET_CELL)
	var site: String=Candidate.pick_site(Candidate.TARGET_CELL,data)
	check(not site.is_empty(),"real deterministic third parcel")
	check(site not in ["building:-1:0:0","building:-1:0:3"],"not an approved property")
	var local: Vector2=Vector2.ZERO
	for lot in data.buildings:
		if lot.id==site: local=lot.position;break
	if not scene.presenter.presented.has(Candidate.TARGET_CELL):
		scene.presenter.sync_at(local,25)
	var home: Node3D
	var count: int=0
	var green: int=0
	var tile: int=0
	for chunk in scene.presenter.presented.values():
		for node in chunk.get_children():
			if node.has_node("CasaModelo"):green+=1
			if node.has_node("CasaTejas"):tile+=1
			if node.has_node("CasaDosPlantas"):
				count+=1
				home=node
	check(count==1 and is_instance_valid(home),"one candidate in real presented world")
	check(green==1 and tile==1,"both selected houses remain")
	if not is_instance_valid(home):quit(1);return
	var shell: Node3D=home.get_node("CasaDosPlantas")
	check(home.get_meta("building_id")==site,"same lot identity")
	check(shell.get_meta("floor_rise")==3.10,"metric floor elevation")
	check(shell.has_node("GroundFacade") and shell.has_node("UpperFacade"),"independent facade storeys")
	check(shell.has_node("RoofSlab") and shell.has_node("Tinaco"),"roof geometry and equipment")
	check(shell.has_node("DrainPipe"),"actual drainage geometry")
	check(home.collision.get_child_count()>0,"original collision retained")
	var count_mesh: int=shell.find_children("*","MeshInstance3D",true,false).size()
	check(count_mesh>70 and count_mesh<250,"bounded authored mesh count")
	home.set_world_detail(true)
	check(not home.world_detail.visible,"LOD cannot revive old shell")
	if not output.is_empty() and DisplayServer.get_name()!="headless":
		DirAccess.make_dir_recursive_absolute(output)
		var at: Vector3=home.to_global(Vector3(0,0,home.dimensions.z*.5+2.0))
		var w: Vector2=scene.presenter.origin.to_world(Vector2(at.x,at.z))
		scene.player.position=Vector3(at.x,scene.presenter.field.height_at(w.x,w.y)+.15,at.z)
		scene.camera_visibility.clear()
		scene.global_sim.clock.seconds=200
		scene.hud_clock=1.0
		scene.update_view(false)
		scene.camera.position=scene.player.position+Vector3(13,15.5,13)
		scene.camera.look_at(scene.player.position+Vector3.UP*.5)
		scene.camera.size=18.5
		for i in range(5): await process_frame
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png(output.path_join("01-player-camera.png"))==OK,"actual player viewport")
		scene.global_sim.clock.seconds=650
		scene.hud_clock=1.0
		scene.update_view(false)
		for i in range(5): await process_frame
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png(output.path_join("02-night-camera.png"))==OK,"actual night viewport")
	print("C06_PREVIEW ",JSON.stringify({"checks":checks,"failures":failures,"site":site,"mesh_count":count_mesh}))
	scene.queue_free()
	for i in range(8):await process_frame
	quit(0 if failures==0 else 1)
