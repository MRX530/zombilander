extends SceneTree
const Screen = preload("res://scripts/open_world/exploration_input.gd")
const Actor = preload("res://scripts/open_world/population/zombie_actor.gd")
const Combat = preload("res://scripts/open_world/population/zombie_combat.gd")
var failures: int = 0
var output: String = ""
func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="): output = arg.trim_prefix("--output=")
	call_deferred("run")
func check(ok: bool,label: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: "+label)
func key(code: int,down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.pressed = down
	Input.parse_input_event(e)
func shot(label: String) -> void:
	if output.is_empty() or DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	check(img!=null and not img.is_empty() and img.save_png(output.path_join(label+".png"))==OK,"capture "+label)
func click(scene,at: Vector2) -> void:
	Input.warp_mouse(at)
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.position = at
	e.pressed = true
	# Use actual gameplay input handler rather than directly inflicting damage.
	scene._unhandled_input(e)
	e.pressed = false
	scene._input(e)
func run() -> void:
	root.size = Vector2i(640,360)
	if not output.is_empty(): DirAccess.make_dir_recursive_absolute(output)
	var scene = load("res://scenes/open_world_exploration.tscn").instantiate()
	root.add_child(scene)
	var start: int = Time.get_ticks_msec()
	while scene.preparing and Time.get_ticks_msec()-start<90000: await process_frame
	if scene.preparing:
		push_error("FAIL: warmup timeout")
		quit(1)
		return
	scene.select_quality(2)
	var first: Vector3 = scene.player.position
	key(KEY_D,true)
	for i in range(60): await physics_frame
	var walked: float = scene.player.position.distance_to(first)
	var run_start: Vector3 = scene.player.position
	key(KEY_SHIFT,true)
	for i in range(60): await physics_frame
	var ran: float = scene.player.position.distance_to(run_start)
	var sprint_clip: String = scene.player_visual.animator.current_animation
	await shot("sprint")
	key(KEY_D,false)
	key(KEY_SHIFT,false)
	for i in range(15): await physics_frame
	check(walked>1.0 and ran>walked*1.25,"real sprint faster than walk")
	check(sprint_clip==str(scene.player_visual.run_clip),"sprint selects run animation")
	# Late presentation must resume the attack phase instead of showing idle.
	var probe := Actor.new()
	root.add_child(probe)
	probe.setup(0)
	probe.display(Vector3.ZERO,Vector2.RIGHT,1.0/60.0,false,0.0,true,0.20,0.0)
	check(absf(probe.visual.attack_phase()-0.20)<0.001,"late infected model samples existing windup")
	check(absf(angle_difference(probe.rotation.y,-PI*0.5))<0.001,"committed infected faces target immediately")
	probe.display(Vector3.ZERO,Vector2.RIGHT,1.0/60.0,false,0.0,false,0.0,0.90)
	check(absf(probe.visual.attack_phase()-0.50)<0.001,"infected recovery samples population clock")
	probe.display(Vector3.ZERO,Vector2.RIGHT,1.0/60.0,false,0.0,false,0.0,0.0)
	check(probe.visual.attack_timer==0.0,"infected leaves attack when cooldown ends")
	probe.free()
	var origin: Vector2 = scene.presenter.origin.to_world(Vector2(scene.player.position.x,scene.player.position.z))
	# Controlled combat fixture in the real loaded world; choose unobstructed
	# direction and place a stationary infected 1.8 m away. No production changes.
	var chosen := Vector2.ZERO
	for direction in [Vector2.RIGHT,Vector2.LEFT,Vector2.UP,Vector2.DOWN,Vector2(1,1).normalized(),Vector2(-1,-1).normalized()]:
		var candidate: Vector2 = origin+direction*1.8
		if scene.presenter.presented.has(scene.world.cell_at(candidate)) and scene.zombies.routes.clear_line(origin,candidate):
			chosen = direction
			break
	check(chosen!=Vector2.ZERO,"clear controlled target position")
	var target: Vector2 = origin+chosen*1.8
	var cell: Vector2i = scene.world.cell_at(target)
	var z: Dictionary = {"position":target,"target":target,"memory":0.0,"hp":60.0,"windup":0.0,"cooldown":100.0,"facing":-chosen}
	scene.world.active[cell].zombies["int1907_probe"] = z
	# A locked direction is committed, then the world map is opened before contact.
	var damage: float = scene.survival.melee_damage()
	scene.melee.begin(chosen,damage,scene.survival.weapon_profile())
	scene.player_visual.strike(scene.melee.style,scene.melee.windup,scene.melee.duration-scene.melee.windup)
	scene.world_map.show()
	for i in range(24): await physics_frame
	var modal_hp: float = z.hp
	check(not scene.melee.active() and is_equal_approx(modal_hp,60.0),"open map cancels committed attack before damage")
	scene.world_map.hide()
	scene._clear_attack_input()
	# Restore the fixture so the second swing is independent of the first.
	z.hp = 60.0
	z.position = target
	z.target = target
	z.cooldown = 100.0
	var local: Vector2 = scene.presenter.origin.to_local(target)
	var cursor: Vector2 = scene.camera.unproject_position(Vector3(local.x,scene.player.position.y,local.y))
	click(scene,cursor)
	# Moving the pointer after clicking must not redirect the committed strike.
	Input.warp_mouse(scene.camera.unproject_position(scene.player.position-Vector3(chosen.x,0,chosen.y)*3.0))
	await physics_frame
	await physics_frame
	check(scene.melee.active(),"mouse input starts committed attack")
	check(absf(scene.player_visual.attack_phase()-scene.melee.elapsed)<0.001,"player animation shares authoritative combat clock")
	check(scene.melee.direction.dot(chosen)>0.98,"buffered click preserves event direction without display-dependent override")
	var early_hp: float = z.hp
	for i in range(8): await physics_frame
	check(is_equal_approx(z.hp,early_hp),"no damage during windup")
	await shot("windup")
	for i in range(14): await physics_frame
	var hit_hp: float = z.hp
	check(hit_hp<early_hp,"actual melee contact reduces infected HP")
	await shot("contact")
	for i in range(32): await physics_frame
	check(is_equal_approx(z.hp,hit_hp),"single damage event through recovery")
	print("COMBAT_PLAY ",JSON.stringify({"walk_m":walked,"run_m":ran,"run_clip":sprint_clip,"modal_hp":modal_hp,"before_contact_hp":early_hp,"after_contact_hp":hit_hp,"final_hp":z.hp,"player_hp":scene.health,"failures":failures}))
	scene.queue_free()
	for i in range(12): await process_frame
	if DisplayServer.get_name()!="headless": await create_timer(0.25).timeout
	quit(0 if failures==0 else 1)
