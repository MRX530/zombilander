extends SceneTree
const Director = preload("res://scripts/wave_director.gd")
const Rules = preload("res://scripts/rules.gd")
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
	check(Rules.kind_health(3)==4.0,"boss durability remains high without excessive HP inflation")
	for level in range(1,11):
		var easy: Dictionary = Director.make_plan(level,0,123)
		var normal: Dictionary = Director.make_plan(level,1,123)
		var hard: Dictionary = Director.make_plan(level,2,123)
		check(easy.kinds.size()<=normal.kinds.size() and normal.kinds.size()<=hard.kinds.size(),"difficulty population ordering")
		check(Rules.enemy_health(level,0)<Rules.enemy_health(level,1) and Rules.enemy_health(level,1)<Rules.enemy_health(level,2),"difficulty HP ordering")
		check(not easy.kinds.has(4) and not normal.kinds.has(4) and not hard.kinds.has(4),"no raiders in ordinary horde plans")
	for difficulty in range(3):
		var previous = 0
		for level in range(1,51):
			var plan = Director.make_plan(level,difficulty,123)
			check(plan.kinds.size()>=previous,"level progression")
			previous = plan.kinds.size()
			check(plan.group_ends.back()==plan.kinds.size(),"group sum")
			var start = 0
			for end in plan.group_ends:
				check(end>start,"no empty groups")
				start = end
			check(plan==Director.make_plan(level,difficulty,123),"seed determinism")
			if level<=10:
				check(plan.kinds.count(3)==(1 if level in [5,10] else 0),"boss levels")
				if level<4: check(not 2 in plan.kinds,"no premature brutes")
				if level<6: check(not 5 in plan.kinds,"no premature screamers")
				if level<7: check(not 6 in plan.kinds,"no premature toxic")
				if level>=6: check(5 in plan.kinds,"screamer guarantee")
				if level>=7: check(6 in plan.kinds,"toxic guarantee")
	var scene = load("res://scenes/arena.tscn")
	var game = scene.instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.checkpoint_path = "user://wave-level-test.cfg"
	Checkpoint.erase(game.checkpoint_path)
	game.start_game(1)
	await process_frame
	game.wave = 2
	game.begin_day()
	game.begin_night()
	var end = game.wave_plan.group_ends[0]
	for i in range(end):
		game.tick_wave_spawns(10.0)
	check(game.spawn_slot==end and game.enemies.size()==end,"first group spawned")
	var clock = game.spawn_clock
	game.tick_wave_spawns(10.0)
	check(game.spawn_slot==end and game.spawn_clock==clock,"next group waits for clear")
	check(game.wave_progress_text()=="Elimina el grupo actual","group objective")
	while not game.enemies.is_empty():
		game.damage_enemy(0,2000,Vector3.ZERO)
	check(game.wave_progress_text().contains("Siguiente grupo"),"countdown status")
	game.tick_wave_spawns(1.0)
	check(game.spawn_slot==end,"rest period respected")
	check(game.save_checkpoint(true),"save between groups")
	var saved = Checkpoint.read(game.checkpoint_path)
	check(saved.night.plan.group_ends==game.wave_plan.group_ends,"group boundaries persisted")
	var invalid_level: Dictionary = saved.duplicate(true)
	invalid_level.bat_level = 9
	check(not Checkpoint.valid(invalid_level),"reject unsupported weapon upgrade")
	invalid_level = saved.duplicate(true)
	invalid_level.night.kills_at_dusk = saved.kills+1
	check(not Checkpoint.valid(invalid_level),"reject impossible dusk kill count")
	var bad = saved.duplicate(true)
	bad.night.plan.group_ends[0] = 0
	check(not Checkpoint.valid(bad),"malformed groups rejected")
	var legacy = saved.duplicate(true)
	for key in ["group_ends","group_intervals","breather"]: legacy.night.plan.erase(key)
	check(Checkpoint.valid(legacy),"legacy night plan remains valid")
	var resumed = scene.instantiate()
	root.add_child(resumed)
	resumed.set_physics_process(false)
	resumed.checkpoint_path = game.checkpoint_path
	check(resumed.resume_game() and resumed.spawn_clock==game.spawn_clock,"resume between groups")
	resumed.tick_wave_spawns(10.0)
	check(resumed.spawn_slot==end+1 and resumed.enemies.size()==1,"resume next group exactly once")
	Checkpoint.erase(game.checkpoint_path)
	game.queue_free()
	resumed.queue_free()
	await process_frame
	print("Wave levels: %d checks, %d failures" % [checks,failures])
	quit(0 if failures==0 else 1)
