extends SceneTree
const Checkpoint = preload("res://scripts/checkpoint.gd")
const Preferences = preload("res://scripts/preferences.gd")
const Director = preload("res://scripts/wave_director.gd")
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
	var prefs = Preferences.new()
	var pref_path = "user://beta-settings-test.cfg"
	prefs.values.volume = 40
	prefs.values.sensitivity = 2
	prefs.values.large_ui = true
	check(prefs.save_file(pref_path),"save options")
	var loaded = Preferences.new()
	loaded.load_file(pref_path)
	check(loaded.values==prefs.values,"settings round trip")
	check(Preferences.slot_filename(0)!=Preferences.slot_filename(1) and Preferences.slot_filename(1)!=Preferences.slot_filename(2),"distinct slots")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(pref_path))
	var scene = load("res://scenes/arena.tscn")
	var game = scene.instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.checkpoint_path = "user://beta-night-test.cfg"
	Checkpoint.erase(game.checkpoint_path)
	game.start_game(1)
	await process_frame
	game.remaining = -0.01
	game.begin_night()
	check(game.remaining==0.0,"automatic night transition clamps timer")
	game.spawn_enemy()
	game.pending -= 1
	game.enemies[0].node.position = Vector3(10,0,11)
	game.enemies[0].hp -= 3.0
	game.enemies[0].windup = 0.2
	game.enemies[0].attack_player = true
	game.spawn_clock = 0.5
	check(game.save_checkpoint(true),"explicit night save")
	var saved = Checkpoint.read(game.checkpoint_path)
	check(saved.has("night") and saved.night.enemies.size()==1,"night enemy persisted")
	var invalid = saved.duplicate(true)
	invalid.night.pending = 999
	check(not Checkpoint.valid(invalid),"reject corrupted night plan")
	var resumed = scene.instantiate()
	root.add_child(resumed)
	resumed.set_physics_process(false)
	resumed.checkpoint_path = game.checkpoint_path
	check(resumed.resume_game(),"resume night")
	check(resumed.phase==2 and resumed.pending==game.pending and resumed.spawn_slot==game.spawn_slot,"wave progress restored")
	check(resumed.enemies.size()==1 and resumed.enemies[0].hp==game.enemies[0].hp and resumed.enemies[0].node.position.is_equal_approx(game.enemies[0].node.position),"enemy state restored")
	check(is_equal_approx(resumed.enemies[0].windup,0.2) and resumed.enemies[0].attack_player,"attack windup restored")
	check(resumed.rng.state==game.rng.state,"random generator state restored")
	check(resumed.save_checkpoint(true),"night re-save")
	var separate_path = "user://beta-independent-test.cfg"
	Checkpoint.erase(separate_path)
	check(Checkpoint.write(saved,separate_path),"independent slot save")
	Checkpoint.erase(separate_path)
	check(not Checkpoint.read(game.checkpoint_path).is_empty(),"deleting independent slot preserves active save")
	resumed.preferences.values.quality = 0
	resumed.preferences.values.reduced_fx = true
	resumed.preferences.apply(resumed)
	check(resumed.enemy_limit()==16 and not resumed.combat_fx.enabled,"low performance settings")
	resumed.preferences.values.quality = 1
	resumed.preferences.values.reduced_fx = false
	resumed.preferences.apply(resumed)
	check(resumed.enemy_limit()>=24 and resumed.combat_fx.enabled,"restore graphics quality")
	for wave in range(1,101):
		for level in range(3):
			var plan = Director.make_plan(wave,level,187+wave,0,[],1.25)
			check(plan.kinds.size()>=4 and plan.kinds.size()<=100 and plan.kinds.size()==plan.sides.size() and plan.interval>=0.35,"bounded wave %d / %d" % [wave,level])
	Checkpoint.erase(game.checkpoint_path)
	game.queue_free()
	resumed.queue_free()
	await process_frame
	print("Beta integration: %d checks, %d failures" % [checks,failures])
	quit(0 if failures==0 else 1)
