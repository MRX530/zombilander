extends SceneTree
const Pattern = preload("res://scripts/attack_pattern.gd")
const Geometry = preload("res://scripts/combat_geometry.gd")
const Armory = preload("res://scripts/armory.gd")
const Checkpoint = preload("res://scripts/checkpoint.gd")
var checks = 0
var failures = 0
func check(ok: bool,label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+label)
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	check(Pattern.select(3,0)==Pattern.SLAM and Pattern.select(3,1)==Pattern.SWEEP,"boss alternates patterns")
	check(Pattern.contains(Vector3.ZERO,Vector3.FORWARD,Vector3(0,0,-1),Pattern.CLAW),"front hit")
	check(not Pattern.contains(Vector3.ZERO,Vector3.FORWARD,Vector3(0,0,1),Pattern.CLAW),"rear safe")
	check(Pattern.contains(Vector3.ZERO,Vector3.FORWARD,Vector3(0,0,2),Pattern.SLAM),"slam radial")
	check(not Pattern.contains(Vector3.ZERO,Vector3.FORWARD,Vector3(0,0,3),Pattern.SLAM),"slam range")
	check(Pattern.windup(3,Pattern.SLAM,true)<Pattern.windup(3,Pattern.SLAM,false),"enraged timing")
	var scene = load("res://scenes/arena.tscn")
	var game = scene.instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.checkpoint_path = "user://combat-test.cfg"
	Checkpoint.erase(game.checkpoint_path)
	game.start_game(1)
	await process_frame
	game.begin_night()
	game.spawn_enemy()
	game.pending -= 1
	var enemy = game.enemies[0]
	game.player.position = Vector3(10,0,10)
	game.player.rotation = Vector3.ZERO
	enemy.node.position = Vector3(10,0,8.5)
	enemy.hp = 100.0
	enemy.max_hp = 100.0
	game.attack()
	check(enemy.hp==100.0 and game.melee_clock>0.0,"damage waits for contact")
	game.tick_melee(0.05)
	check(enemy.hp==100.0,"no early hit")
	game.tick_melee(0.1)
	check(enemy.hp<100.0,"contact damage")
	var hp = enemy.hp
	game.attack_clock = 0.0
	game.attack()
	check(game.try_dodge(Vector3.RIGHT),"dodge cancels windup")
	game.tick_melee(1.0)
	check(enemy.hp==hp and game.melee_clock==0.0,"cancelled attack never hits")
	game.motion.reset()
	game.player_invulnerability = 0.0
	enemy.kind = 3
	enemy.hp = 100.0
	enemy.max_hp = 100.0
	enemy.node.position = Vector3(10,0,11.7)
	game.start_enemy_attack(enemy,-1,game.player.position)
	check(enemy.pattern==Pattern.SLAM and enemy.warning.visible,"boss warning appears")
	var player_hp = game.player_hp
	game.player.position = Vector3(10,0,8.0)
	game.update_enemies(2.0)
	check(game.player_hp==player_hp and not enemy.warning.visible,"leave slam radius")
	game.player.position = Vector3(10,0,10)
	game.start_enemy_attack(enemy,-1,game.player.position)
	check(enemy.pattern==Pattern.SWEEP,"next boss pattern")
	game.player.position = Vector3(10,0,13)
	game.update_enemies(2.0)
	check(game.player_hp==player_hp,"sweep rear safe")
	game.player.position = Vector3(10,0,10)
	game.start_enemy_attack(enemy,-1,game.player.position)
	game.update_enemies(2.0)
	check(game.player_hp<player_hp,"slam connects")
	enemy.hp = 40.0
	game.start_enemy_attack(enemy,-1,game.player.position)
	check(enemy.windup<0.9,"enraged sweep")
	check(game.save_checkpoint(true),"save attack warning")
	var saved = Checkpoint.read(game.checkpoint_path)
	check(saved.night.enemies[0].pattern==Pattern.SWEEP,"attack pattern persisted")
	var resumed = scene.instantiate()
	root.add_child(resumed)
	resumed.set_physics_process(false)
	resumed.checkpoint_path = game.checkpoint_path
	check(resumed.resume_game(),"resume combat")
	check(resumed.enemies[0].warning.visible and resumed.enemies[0].sequence==enemy.sequence,"restore telegraph and sequence")
	Checkpoint.erase(game.checkpoint_path)
	game.queue_free()
	resumed.queue_free()
	await process_frame
	print("Combat integration: %d checks, %d failures" % [checks,failures])
	quit(0 if failures==0 else 1)
