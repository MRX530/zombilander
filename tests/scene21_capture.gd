extends SceneTree
var output: String = "/tmp/scene21"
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
		push_error("FAIL: warmup timeout")
		quit(1)
		return
	scene.select_quality(2)
	scene.set_physics_process(false)
	scene.set_process(false)
	var nav = scene.zombies.routes
	scene.zombies.update_obstacles()
	var origin: Vector2 = scene.presenter.origin.to_world(Vector2(scene.player.position.x,scene.player.position.z))
	# Select a real clear plaza or road near the player, keeping the world geometry.
	var best: Vector2 = origin
	var points: Array[Vector2] = []
	for x in range(-16,17,4):
		for y in range(-16,17,4):
			var p: Vector2 = origin+Vector2(x,y)
			if nav.blocked_point(p) or not scene.presenter.presented.has(scene.world.cell_at(p)): continue
			var candidate: Array[Vector2] = []
			for i in range(8):
				var q: Vector2 = p+Vector2.from_angle(i*TAU/8.0)*3.6
				if scene.presenter.presented.has(scene.world.cell_at(q)) and nav.clear_line(q,p): candidate.append(q)
			if candidate.size()>points.size():
				best = p
				points = candidate
			if points.size()==8: break
		if points.size()==8: break
	if points.size()<6:
		push_error("FAIL: insufficient clear space")
		quit(1)
		return
	var local: Vector2 = scene.presenter.origin.to_local(best)
	scene.player.position = Vector3(local.x,scene.presenter.field.height_at(best.x,best.y)+0.15,local.y)
	scene.camera.position = scene.player.position+Vector3(13,15.5,13)
	scene.camera.look_at(scene.player.position+Vector3.UP*0.5)
	scene.camera.size = 12.0
	# Controlled group in the actual game; no changes to production population.
	for cell in scene.world.active: scene.world.active[cell].zombies.clear()
	var ids: Array[String] = []
	for i in range(points.size()):
		var p: Vector2 = points[i]
		var id: String = "scene21_"+str(i)
		ids.append(id)
		scene.world.active[scene.world.cell_at(p)].zombies[id] = {"position":p,"target":p,"memory":0.0,"hp":60.0,"facing":(best-p).normalized()}
	var attacks: Array[String] = []
	for i in range(8): scene.zombies.sync_visuals(best,0.016,attacks)
	scene.camera_visibility.step(scene.camera,scene.player.position,scene.presenter.presented,1.0)
	var before: bool = await shot("01-approach")
	var peak: int = 0
	var contact: float = 0.0
	var active: int = 0
	var after: bool = false
	var context: Dictionary = scene.zombies.simulation_context(best)
	context["focus"] = best
	context["advanced_steer"] = nav.advance
	for i in range(90):
		nav.begin_tick()
		scene.world.step(0.05,context)
		scene.zombies.sync_visuals(best,0.05,scene.world.simulation.attacks)
		active = 0
		for cell in scene.world.active:
			for id in scene.world.active[cell].zombies:
				if float(scene.world.active[cell].zombies[id].get("windup",0.0))>0.0: active += 1
		peak = maxi(peak,active)
		contact += scene.world.simulation.damage_dealt
		if active==2 and not after:
			for j in range(3): await process_frame
			after = await shot("02-coordination")
		if i%15==0: await process_frame
	var final: bool = await shot("03-group")
	var ok: bool = before and after and final and peak==2 and contact>0.0
	print("SCENE21_CAPTURE ",JSON.stringify({"captures":before and after and final,"actors":ids.size(),"peak_windups":peak,"simulated_damage":contact,"chunks":scene.presenter.presented.size(),"player_hp":scene.health}))
	scene.queue_free()
	for i in range(5): await process_frame
	quit(0 if ok else 1)
