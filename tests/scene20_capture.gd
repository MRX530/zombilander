extends SceneTree
var output: String = "/tmp/scene20"
var failures: int = 0
func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="): output = arg.trim_prefix("--output=")
	call_deferred("run")
func check(ok: bool,label: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: "+label)
func shot(label: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	check(img!=null and not img.is_empty() and img.save_png(output.path_join(label+".png"))==OK,"capture "+label)
func attack(scene,direction: Vector2) -> void:
	check(scene.melee.begin(direction,scene.survival.melee_damage(),scene.survival.weapon_profile()),"commit swing")
	scene.player_visual.strike(scene.melee.style,scene.melee.windup,scene.melee.duration-scene.melee.windup)
func run() -> void:
	root.size = Vector2i(640,360)
	DirAccess.make_dir_recursive_absolute(output)
	var scene = load("res://scenes/open_world_exploration.tscn").instantiate()
	root.add_child(scene)
	var start: int = Time.get_ticks_msec()
	while scene.preparing and Time.get_ticks_msec()-start<120000: await process_frame
	if scene.preparing:
		push_error("FAIL: warmup")
		quit(1)
		return
	scene.select_quality(2)
	scene.exterior_zoom = 12.0
	scene.camera.size = 12.0
	# Controlled infected in the real scene, with normal damage and clocks.
	for cell in scene.world.active:
		scene.world.active[cell].zombies.clear()
	var origin: Vector2 = scene.presenter.origin.to_world(Vector2(scene.player.position.x,scene.player.position.z))
	var chosen := Vector2.ZERO
	for direction in [Vector2.LEFT,Vector2.UP,Vector2.RIGHT,Vector2.DOWN]:
		var p: Vector2 = origin+direction*1.35
		if scene.presenter.presented.has(scene.world.cell_at(p)) and scene.zombies.routes.clear_line(origin,p):
			chosen = direction
			break
	if chosen==Vector2.ZERO:
		push_error("FAIL: no clear test direction")
		quit(1)
		return
	var target: Vector2 = origin+chosen*1.35
	var cell: Vector2i = scene.world.cell_at(target)
	var hp: float = scene.survival.melee_damage()*1.5
	var infected: Dictionary = {"position":target,"target":target,"memory":0.0,"hp":hp,"windup":0.0,"cooldown":100.0,"facing":-chosen}
	var id: String = "scene20_probe"
	scene.world.active[cell].zombies[id] = infected
	var attacks: Array[String] = []
	scene.zombies.sync_visuals(origin,0.0,attacks)
	check(scene.zombies.actors.has(id),"presented fixture")
	attack(scene,chosen)
	for i in range(120):
		if scene.melee.elapsed>=scene.melee.windup*0.5: break
		await physics_frame
	check(is_equal_approx(infected.hp,hp),"no damage before contact")
	await shot("01-windup")
	for i in range(120):
		if infected.hp<hp: break
		await physics_frame
	var after_hit: float = infected.hp
	check(after_hit<hp and after_hit>0.0,"nonlethal damage")
	check(not scene.visual_fx.particles.is_empty(),"contact emits impact")
	await shot("02-impact")
	for i in range(120):
		if not scene.melee.active(): break
		await physics_frame
	check(is_equal_approx(infected.hp,after_hit),"one damage event")
	attack(scene,chosen)
	for i in range(120):
		if scene.zombies.dying.has(id): break
		await physics_frame
	check(not scene.world.active[cell].zombies.has(id) and scene.zombies.dying.has(id),"death removes logical actor and retains visual")
	for i in range(48): await physics_frame
	await shot("03-fall")
	print("SCENE20_CAPTURE ",JSON.stringify({"initial_hp":hp,"after_hit":after_hit,"killed":not scene.world.active[cell].zombies.has(id),"player_hp":scene.health,"chunks":scene.presenter.presented.size(),"failures":failures}))
	scene.queue_free()
	for i in range(8): await process_frame
	quit(0 if failures==0 else 1)
