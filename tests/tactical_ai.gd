extends SceneTree
const EnemyBrain = preload("res://scripts/enemy_brain.gd")
const Pattern = preload("res://scripts/attack_pattern.gd")
const Factions = preload("res://scripts/factions.gd")
const Checkpoint = preload("res://scripts/checkpoint.gd")
const Navigation = preload("res://scripts/navigation.gd")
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
	var game = load("res://scenes/arena.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.checkpoint_path = "user://tactical-ai.cfg"
	Checkpoint.erase(game.checkpoint_path)
	game.start_game(1)
	await process_frame
	game.begin_night()
	game.spawn_enemy()
	game.pending -= 1
	var enemy = game.enemies[0]
	var ally = game.companions.members[0]
	enemy.node.position = Vector3(10,0,10)
	game.player.position = Vector3(10,0,15)
	ally.node.position = Vector3(13,0,10)
	ally.hp = 20.0
	enemy.kind = 1
	check(EnemyBrain.choose(game,enemy,enemy.node.position,0.1).actor==0,"runner prioritizes exposed weak survivor")
	ally.node.position = Vector3(-20,0,20)
	enemy.memory_clock = 0
	enemy.kind = 2
	check(EnemyBrain.choose(game,enemy,enemy.node.position,0.1).actor==-2,"brute pressures refuge")
	enemy.kind = 1
	enemy.lane = 0
	var left = EnemyBrain.approach(game,enemy,enemy.node.position,game.player.position,-1)
	enemy.lane = 1
	var right = EnemyBrain.approach(game,enemy,enemy.node.position,game.player.position,-1)
	check(left.x<10.0 and right.x>10.0 or left.x>10.0 and right.x<10.0,"alternating flanking lanes")
	check(EnemyBrain.approach(game,enemy,enemy.node.position,Vector3(10,0,12),-1)==Vector3(10,0,12),"flank converges at close range")
	enemy.kind = 3
	enemy.sequence = 0
	ally.hp = 100.0
	ally.morale = 100.0
	ally.node.position = Vector3(10,0,11.5)
	game.start_enemy_attack(enemy,0,ally.node.position)
	check(game.companions.hazard_score(ally.node.position)>0.0,"ally detects boss danger zone")
	var safe = game.companions.evasive_position(ally.node.position)
	check(game.companions.hazard_score(safe)==0.0 and not Navigation.blocked(ally.node.position,safe,game.ai_navigation.all_rects()),"ally finds reachable safe position")
	var before = ally.node.position
	game.companions.step(0.1)
	check(ally.node.position.distance_to(before)>0.01,"ally actually evades telegraphed attack")
	game.player.position = Vector3(14,0,14)
	enemy.warning.hide()
	enemy.windup = 0.0
	enemy.pattern = Pattern.NONE
	enemy.remembered_actor = -1
	enemy.memory_clock = 2.0
	check(game.save_checkpoint(true),"tactical checkpoint")
	var data = Checkpoint.read(game.checkpoint_path)
	check(data.night.enemies[0].lane==1 and data.night.enemies[0].remembered_actor==-1,"persist tactical assignment")
	var faction = Factions.new()
	faction.groups[0].food = 3
	faction.reputation[0] = -100
	check(faction.choose_action(0,2)=="Recolectar","starvation overrides hostile intent")
	faction.groups[0].food = 30
	faction.groups[0].metal = 20
	check(faction.choose_action(0,2)=="Incursión","supplied hostile faction plans raid")
	faction.reputation[0] = 80
	check(faction.choose_action(0,2)=="Apoyar","supplied allied faction prioritizes support")
	for day in range(1,101): faction.advance_day(day,43)
	check(Factions.valid_snapshot(faction.snapshot()),"bounded economy after 100 days")
	Checkpoint.erase(game.checkpoint_path)
	game.queue_free()
	await process_frame
	print("Tactical AI: %d checks, %d failures" % [checks,failures])
	quit(0 if failures==0 else 1)
