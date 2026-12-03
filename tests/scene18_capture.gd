extends SceneTree
var output: String = "/tmp/scene18"
var infected_only: bool = false
func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="): output = arg.trim_prefix("--output=")
		elif arg=="--infected-only": infected_only = true
	call_deferred("run")
func shot(label: String) -> bool:
	for i in range(2): await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	return img!=null and not img.is_empty() and img.save_png(output.path_join(label+".png"))==OK
func key(down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_D
	event.pressed = down
	Input.parse_input_event(event)
func closeup(scene,actor: Node3D,label: String) -> bool:
	var center: Vector3 = actor.global_position+Vector3.UP*0.9
	var front: Vector3 = -actor.global_basis.z
	scene.camera.size = 4.2
	scene.camera.position = center+front*4.0+Vector3(2.0,3.0,0.0)
	scene.camera.look_at(center)
	return await shot(label)
## Focus the closest real population member when the spawn has no nearby
## infected. No synthetic characters or changes to their world identities.
func select_infected(scene) -> Array:
	var actors: Array = scene.zombies.actors.values()
	if not actors.is_empty(): return actors
	var focus: Vector2 = scene.presenter.origin.to_world(Vector2(scene.player.position.x,scene.player.position.z))
	var nearest := Vector2.INF
	var distance: float = INF
	for cell in scene.presenter.presented:
		if not scene.world.active.has(cell): continue
		for data in scene.world.active[cell].zombies.values():
			var d: float = focus.distance_squared_to(data.position)
			if d<distance:
				distance = d
				nearest = data.position
	if nearest.is_finite():
		var attacks: Array[String] = []
		scene.zombies.sync_visuals(nearest,0.0,attacks)
	return scene.zombies.actors.values()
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
	var initial: Vector3 = scene.player.position
	var gameplay: bool = false
	if not infected_only:
		key(true)
		for i in range(60): await physics_frame
		key(false)
		gameplay = await shot("01-gameplay")
	var travel: float = scene.player.position.distance_to(initial)
	scene.set_physics_process(false)
	scene.set_process(false)
	scene.survival_hud.hide()
	var humans: Array = scene.human_visuals.actors.values()
	var zombies: Array = select_infected(scene)
	humans.sort_custom(func(a,b): return a.position.distance_squared_to(scene.player.position)<b.position.distance_squared_to(scene.player.position))
	zombies.sort_custom(func(a,b): return a.position.distance_squared_to(scene.player.position)<b.position.distance_squared_to(scene.player.position))
	var human_ok: bool = false
	var zombie_ok: bool = false
	if not infected_only and not humans.is_empty(): human_ok = await closeup(scene,humans[0],"02-survivor")
	if not zombies.is_empty(): zombie_ok = await closeup(scene,zombies[0],"03-infected")
	var ok: bool = zombie_ok and not scene.dead and (infected_only or (gameplay and human_ok and travel>1.0))
	print("SCENE18_CAPTURE ",JSON.stringify({"gameplay":gameplay,"human":human_ok,"zombie":zombie_ok,"travel_m":travel,"humans":humans.size(),"zombies":zombies.size(),"health":scene.health,"chunks":scene.presenter.presented.size()}))
	scene.queue_free()
	for i in range(8): await process_frame
	quit(0 if ok else 1)
