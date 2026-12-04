extends SceneTree
const District = preload("res://scripts/district.gd")
const Arena = preload("res://scripts/arena.gd")
const Director = preload("res://scripts/wave_director.gd")
const Rules = preload("res://scripts/rules.gd")
const Checkpoint = preload("res://scripts/checkpoint.gd")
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
	var game = load("res://scenes/arena.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.checkpoint_path = "user://world-test.cfg"
	Checkpoint.erase(game.checkpoint_path)
	game.start_game(1)
	await process_frame
	var world = game.district
	check(Arena.LIMIT==40 and world.sites.size()==3,"expanded district and interiors")
	var site = District.CENTERS[0]
	check(not world.blocked(site+Vector3(0,0,5),site),"interior entrance is walkable")
	check(world.blocked(site+Vector3(-5,0,0),site),"wall blocks lateral approach")
	check(world.ray_distance(site+Vector3(-5,0,0),Vector3.RIGHT,8.0)<5.0,"wall blocks projectiles")
	game.player.position = world.sites[0].p
	world.step(0.1)
	check(world.visited[0],"discover interior")
	var medicine = game.survival.pack.medicine
	check(world.interact() and game.survival.pack.medicine==medicine+2,"cache loot")
	check(world.mission_state==1 and not world.available(0),"contract recovered and cache depleted")
	check(not world.interact(),"cannot loot twice")
	game.player.position = Arena.BENCH+Vector3(-1.8,0,0.8)
	check(world.interact() and world.mission_state==2 and world.completed==1,"deliver mission")
	check(game.save_checkpoint(),"world checkpoint saved")
	var saved = Checkpoint.read(game.checkpoint_path)
	check(saved.district.visited[0] and saved.district.looted[0]==1 and saved.district.completed==1,"world progress persisted")
	world.start_day(2,123)
	check(world.event==1 and not world.event_done,"day two event")
	game.player.position = world.event_position()
	check(world.interact() and world.event_done,"supply event")
	world.start_day(3,123)
	check(world.event==2,"rescue event")
	game.player.position = world.event_position()
	check(world.interact() and world.escorting,"start escort")
	game.player.position = Arena.BENCH+Vector3(-1.8,0,0.8)
	world.event_node.position = game.player.position
	world.step(0.1)
	check(world.event_done and not world.escorting,"rescue completed")
	world.start_day(4,123)
	check(world.available(0) and world.event==3,"cache replenishes and trader appears")
	game.player.position = world.event_position()
	game.metal = 10
	check(world.interact() and game.metal==8,"trader exchange")
	world.weather = 3
	world.apply_weather(0.0,true)
	check(world.sight_factor<1.0 and game.arena.environment.fog_density>0.009,"storm modifies visibility")
	check(world.rain.emitting,"rain emitter active")
	var easy = Director.make_plan(8,1,123,0,[],0.85)
	var hard = Director.make_plan(8,1,123,0,[],1.25)
	check(hard.kinds.size()>easy.kinds.size(),"adaptive horde count")
	check(5 in hard.kinds and 6 in hard.kinds,"special enemies introduced")
	check(Rules.kind_name(5)=="GRITÓN" and Rules.kind_name(6)=="TÓXICO","special enemy identities")
	check(District.valid_snapshot(world.snapshot()),"valid persistent district")
	Checkpoint.erase(game.checkpoint_path)
	game.queue_free()
	await process_frame
	print("World integration: %d checks, %d failures" % [checks,failures])
	quit(0 if failures==0 else 1)
