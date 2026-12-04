extends SceneTree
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
	var game = load("res://scenes/arena.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.checkpoint_path = "user://horde-animation-test.cfg"
	Checkpoint.erase(game.checkpoint_path)
	game.start_game(1)
	await process_frame
	check(game.faction_world.actors.is_empty() and not game.can_trade(0),"no faction world in horde")
	check(not Checkpoint.read(game.checkpoint_path).has("faction_world"),"no faction simulation saved")
	game.player.position = Vector3(-5,0,2)
	game.wood = 30
	game.metal = 30
	check(game.recruit_ally() and game.companions.members[1].role==1,"recruit directly at bench")
	check(game.save_checkpoint() and Checkpoint.read(game.checkpoint_path).members[1].role==1,"independent companion role")
	var actor = game.visual
	actor.strike(0,0.1,0.22)
	actor.animate(false,0.05)
	check(actor.attack_pose()<0.0,"bat prepares")
	actor.animate(false,0.051)
	check(actor.attack_pose()>0.0,"bat contact and follow through")
	var old_side = actor.attack_alternate
	actor.strike(0,0.1,0.22)
	check(actor.attack_alternate!=old_side,"alternate bat swing")
	actor.cancel_strike()
	check(actor.attack_timer==0.0,"attack cancel")
	actor.set_weapon(1)
	actor.strike(1,0.18,0.30)
	actor.animate(false,0.19)
	check(actor.attack_style==1 and actor.weapon_prop.rotation.x>1.0,"axe distinct follow through")
	actor.set_weapon(2)
	actor.set_reload(0.625)
	actor.animate(false,0.016)
	check(actor.reload_fraction==0.5 and actor.weapon_prop.rotation.x>0.4,"crossbow reload motion")
	actor.strike(0,0.1,0.22)
	actor.set_frozen(true)
	var left = actor.attack_timer
	actor.animate(false,0.1)
	check(actor.attack_timer==left,"animation paused")
	actor.set_frozen(false)
	actor.cancel_strike()
	game.begin_night()
	game.spawn_enemy()
	game.pending -= 1
	var e = game.enemies[0]
	e.kind = 3
	e.visual.set_enemy_kind(3)
	game.start_enemy_attack(e,-1,game.player.position)
	check(e.visual.attack_style==e.pattern and is_equal_approx(e.visual.contact_time,e.windup),"boss pose matches gameplay windup")
	check(not 4 in game.wave_plan.kinds,"zombies only")
	Checkpoint.erase(game.checkpoint_path)
	game.queue_free()
	await process_frame
	print("Horde animation: %d checks, %d failures" % [checks,failures])
	quit(0 if failures==0 else 1)
