extends SceneTree
const Checkpoint = preload("res://scripts/checkpoint.gd")
const Arena = preload("res://scripts/arena.gd")
const Navigation = preload("res://scripts/navigation.gd")
var checks = 0
var failures = 0
func check(value: bool,label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error("FAIL: "+label)
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var scene = load("res://scenes/arena.tscn")
	var game = scene.instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.checkpoint_path = "user://mvp-campaign-test.cfg"
	Checkpoint.erase(game.checkpoint_path)
	game.start_game(1)
	await process_frame
	check(game.campaign_goal==10 and game.phase==1,"campaign default goal")
	check(game.objective_text().contains("2 recursos"),"first objective")
	game.player.position = game.pickups[0].node.position
	game.collect()
	game.player.position = game.pickups[0].node.position
	game.collect()
	game.update_tutorial()
	check(game.tutorial_stage>=1,"real resource collection tutorial")
	game.hud.confirm_night()
	check(game.paused and game.phase==1,"night confirmation prevents accidental start")
	game.set_paused(false)
	var kills_before = game.kills
	var total = 0
	var bosses = 0
	# Controlled lifecycle traversal: use actual spawn/damage/reward/save paths.
	# This is deliberately not a human difficulty or performance benchmark.
	for day in range(1,11):
		check(game.wave==day and game.phase==1,"day %d begins" % day)
		game.begin_night()
		check(game.pending>0,"night %d has planned enemies" % day)
		var count = game.pending
		total += count
		bosses += game.wave_plan.kinds.count(3)
		while game.pending>0:
			game.spawn_enemy()
			if game.phase==4 or game.enemies.is_empty():
				check(false,"enemy spawn failed")
				quit(1)
				return
			game.pending -= 1
			var enemy = game.enemies[0]
			check(enemy.node.position.distance_to(game.player.position)>=4.9,"safe spawn")
			game.damage_enemy(0,2000.0,Vector3.ZERO)
			game.combat_fx.step(0.05)
		check(game.enemies.is_empty(),"night %d cleared" % day)
		game.finish_wave()
		if day<10:
			var data = Checkpoint.read(game.checkpoint_path)
			check(not data.is_empty() and data.wave==day+1 and data.campaign_goal==10,"day checkpoint %d" % day)
		await process_frame
	check(game.phase==5 and game.wave==10,"campaign victory")
	check(game.kills==kills_before+total and game.bosses_defeated==bosses and bosses>=2,"campaign accounting")
	check(not game.has_checkpoint(),"completed campaign cannot resume as unfinished")
	game.continue_endless()
	check(game.phase==1 and game.wave==11 and game.campaign_goal==0,"continue endless")
	check(Checkpoint.read(game.checkpoint_path).campaign_goal==0,"endless checkpoint")
	game.defeat()
	check(game.phase==3 and not game.has_checkpoint(),"defeat terminates active slot")
	game.queue_free()
	await process_frame
	print("MVP campaign: %d checks, %d failures" % [checks,failures])
	quit(0 if failures==0 else 1)
