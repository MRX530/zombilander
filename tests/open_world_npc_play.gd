extends SceneTree
## Natural live world, real physics and input. No injected actors or teleportation.
var output: String = ""
var steps: int = 240
func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="): output = arg.trim_prefix("--output=")
		elif arg.begins_with("--steps="): steps = clampi(int(arg.trim_prefix("--steps=")),120,1800)
	call_deferred("run")
func key(down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_D
	event.pressed = down
	Input.parse_input_event(event)
func shot(label: String) -> void:
	if output.is_empty() or DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	if img!=null and not img.is_empty(): img.save_png(output.path_join(label+".png"))
func run() -> void:
	root.size = Vector2i(640,360)
	if not output.is_empty(): DirAccess.make_dir_recursive_absolute(output)
	var scene = load("res://scenes/open_world_exploration.tscn").instantiate()
	root.add_child(scene)
	var start: int = Time.get_ticks_msec()
	while scene.preparing and Time.get_ticks_msec()-start<90000: await process_frame
	if scene.preparing:
		push_error("FAIL: NPC play warmup timeout")
		quit(1)
		return
	scene.select_quality(2)
	var last: Vector2 = scene.presenter.origin.to_world(Vector2(scene.player.position.x,scene.player.position.z))
	var player_travel: float = 0.0
	var visited: Dictionary = {}
	var previous: Dictionary = {}
	var traveled: Dictionary = {}
	var humans: Dictionary = {}
	var infected: Dictionary = {}
	var tasks: Dictionary = {}
	var unpresented: int = 0
	var max_models: int = 0
	await shot("start")
	key(true)
	for i in range(steps):
		await physics_frame
		var pos: Vector2 = scene.presenter.origin.to_world(Vector2(scene.player.position.x,scene.player.position.z))
		player_travel += pos.distance_to(last)
		last = pos
		var cell: Vector2i = scene.world.cell_at(pos)
		visited[cell] = true
		if not scene.presenter.presented.has(cell): unpresented += 1
		var current: Dictionary = {}
		for id in scene.humans.active:
			var actor: Dictionary = scene.humans.active[id]
			if actor.has("sheltered_site"): continue
			var k: String = "h:"+str(id)
			current[k] = actor.position
			humans[k] = true
			tasks[actor.task] = true
		for sector in scene.presenter.presented:
			if not scene.world.active.has(sector): continue
			for id in scene.world.active[sector].zombies:
				var k: String = "z:"+str(id)
				current[k] = scene.world.active[sector].zombies[id].position
				infected[k] = true
		for k in current:
			if previous.has(k): traveled[k] = float(traveled.get(k,0.0))+current[k].distance_to(previous[k])
		previous = current
		max_models = maxi(max_models,scene.zombies.actors.size()+scene.human_visuals.actors.size())
		if i==steps/2: await shot("middle")
	key(false)
	await shot("end")
	var moved_h: int = 0
	var moved_z: int = 0
	for k in traveled:
		if traveled[k]>0.5:
			if k.begins_with("h:"): moved_h += 1
			else: moved_z += 1
	var result: Dictionary = {"steps":steps,"travel_m":player_travel,"cells":visited.size(),"humans_observed":humans.size(),"zombies_observed":infected.size(),"humans_moved":moved_h,"zombies_moved":moved_z,"tasks":tasks.keys(),"max_models":max_models,"unpresented":unpresented,"hp":scene.health,"dead":scene.dead,"routes":scene.zombies.routes.route_stats()}
	print("NPC_PLAY ",JSON.stringify(result))
	if not output.is_empty():
		var f = FileAccess.open(output.path_join("result.json"),FileAccess.WRITE)
		if f!=null: f.store_string(JSON.stringify(result,"  "))
	var ok: bool = player_travel>5.0 and unpresented==0 and not scene.dead and moved_h+moved_z>0
	if not ok: push_error("FAIL: natural NPC play did not move safely")
	scene.queue_free()
	for i in range(12): await process_frame
	if DisplayServer.get_name()!="headless": await create_timer(0.25).timeout
	quit(0 if ok else 1)
