extends SceneTree
const Checkpoint = preload("res://scripts/checkpoint.gd")
const Motion = preload("res://scripts/player_motion.gd")
var checks: int = 0
var failures: int = 0

func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error("FAIL: "+label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var scene = load("res://scenes/arena.tscn") as PackedScene
	if scene==null:
		quit(1)
		return
	var game = scene.instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.checkpoint_path = "user://playability-checkpoint.cfg"
	Checkpoint.erase(game.checkpoint_path)
	if not game.models_ready:
		quit(1)
		return
	game.start_game(1)
	await process_frame
	await physics_frame
	check(game.hud.panel.size.x<=180.0 and game.hud.panel.size.y<=90.0,"three compact vital bars")
	check(game.hud.panel.get_child(0).get_child_count()==3,"only three vital rows")
	check(not game.hud.social_text.visible and not game.hud.dodge_text.visible,"detailed status hidden")
	check(not game.hud.panel.get_global_rect().intersects(game.hud.resource_group.get_global_rect()),"separated resource block")
	check(game.hud.minimap.size.x<=116.0,"compact minimap")
	check(not game.hud.details_panel.visible,"details not obstructing play")
	var start = Vector3(10,0,10)
	game.player.position = start
	game.motion.reset()
	var right = game.movement_direction(Vector2(1,0))
	for i in range(45):
		await physics_frame
		game.move_with_input(Vector2(1,0),false,1.0/60.0)
		game.update_camera(1.0/60.0)
	var displacement: Vector3 = game.player.position-start
	check(displacement.dot(right)>2.5,"actual player body moves screen right")
	check(absf(displacement.dot(game.movement_direction(Vector2(0,1))))<0.15,"no axis drift")
	var screen = root.get_visible_rect().get_center()+Vector2(90,-60)
	check(game.camera.unproject_position(game.aim_at_screen(screen)).distance_to(screen)<0.5,"aim aligned after actual motion")
	for i in range(20):
		await physics_frame
		game.move_with_input(Vector2.ZERO,false,1.0/60.0)
	check(game.motion.velocity.length()<0.15,"actual player brakes")
	var motor = Motion.new()
	for i in range(6): motor.step(Vector3.FORWARD,false,1.0/60.0)
	check(motor.velocity.length()>=Motion.WALK_SPEED*0.99,"full walking speed in 100ms")
	for i in range(4): motor.step(Vector3.BACK,false,1.0/60.0)
	check(motor.velocity.dot(Vector3.BACK)>0.0,"fast direction reversal")
	for i in range(4): motor.step(Vector3.ZERO,false,1.0/60.0)
	check(motor.velocity.length()<0.15,"stop within 67ms")
	check(game.hud.blocks_pointer(game.hud.panel.get_global_rect().get_center()),"HUD blocks accidental attacks")
	game.player.position = Vector3(0,0,2.5)
	game.motion.reset()
	for i in range(100):
		await physics_frame
		game.move_with_input(Vector2.ONE,false,1.0/60.0)
	check(game.player.position.z> -0.35,"player cannot cross solid house")
	check(game.player.position.z<1.0,"player reaches house rather than freezing")
	game.player.position = Vector3(10,0,10)
	game.motion.reset()
	game.stamina = 100.0
	game.begin_night()
	game.spawn_enemy()
	if game.enemies.size()==1:
		var enemy = game.enemies[0]
		enemy["node"].position = game.player.position+Vector3(0,0,1)
		enemy["attack_player"] = true
		enemy["attack_ally"] = -1
		game.player_invulnerability = 0.0
		var hp = game.player_hp
		check(game.try_dodge(Vector3.RIGHT),"dodge enabled in combat")
		game.resolve_enemy_attack(enemy)
		check(game.player_hp==hp,"dodge prevents melee damage")
		game.motion.reset()
		game.resolve_enemy_attack(enemy)
		check(game.player_hp<hp,"damage returns after dodge")
	else:
		check(false,"enemy available")
	game.attack_buffer = 0.1
	game.set_paused(true)
	check(game.attack_buffer==0.0 and game.attack_release_required and not game.aim_marker.visible,"pause isolates controls")
	game.set_paused(false)
	check(game.attack_release_required,"resume requires release before attack")
	var file = game.checkpoint_path
	var initial = Checkpoint.read(file)
	check(not initial.is_empty(),"initial checkpoint exists")
	if not initial.is_empty():
		var new_state = initial.duplicate(true)
		new_state["wood"] = int(initial["wood"])+3
		check(Checkpoint.write(new_state,file),"second checkpoint writes backup")
		var corrupt = ConfigFile.new()
		corrupt.set_value("checkpoint","state",{"version":-1})
		corrupt.save(file)
		check(Checkpoint.read(file)==initial,"invalid primary falls back to valid backup")
		check(Checkpoint.write(new_state,file),"write after primary corruption")
		check(Checkpoint.read_candidate(file+".bak")==initial,"valid backup preserved")
	Checkpoint.erase(file)
	game.queue_free()
	await process_frame
	print("Playability: %d checks, %d failures" % [checks,failures])
	quit(0 if failures==0 else 1)
