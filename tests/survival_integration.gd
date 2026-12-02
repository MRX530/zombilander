extends SceneTree
const Survival = preload("res://scripts/survival.gd")
const Checkpoint = preload("res://scripts/checkpoint.gd")
const Arena = preload("res://scripts/arena.gd")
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
	game.checkpoint_path = "user://survival-test.cfg"
	Checkpoint.erase(game.checkpoint_path)
	game.start_game(1)
	await process_frame
	var s = game.survival
	check(s.carried()==8,"starting inventory")
	check(not s.add("food",25),"capacity enforced")
	s.hunger = 10
	check(s.use(game,"food") and s.hunger==48 and s.pack.food==2,"food consumption")
	s.thirst = 10
	check(s.use(game,"water") and s.thirst==55,"water consumption")
	game.player.position = Arena.BENCH+Vector3(-1.8,0,0.8)
	game.wood = 30
	game.metal = 30
	s.pack.cloth = 4
	check(s.craft(game,"armor") and s.armor==100,"armor crafted")
	check(s.hurt(10,true)<10 and s.infection>0 and s.wound>0,"armor and wound effects")
	check(s.use(game,"medicine") and s.infection==0,"medicine treats infection")
	check(s.transfer(true)>0 and s.carried()==0,"deposit")
	check(s.transfer(false)>0,"withdraw")
	game.player.position = Vector3(10,0,10)
	check(game.defenses.build(1,Vector3(10,0,13),0),"place wall")
	check(not game.defenses.build(0,Vector3(10,0,13),0),"overlap rejected")
	check(game.defenses.blocking(Vector3(10,0,10),Vector3(10,0,15))==0,"wall blocks route")
	check(game.defenses.ray_distance(Vector3(10,0,10),Vector3.BACK,5.0)<3.0,"wall blocks projectiles")
	check(game.ai_navigation.extra_rects.size()==1,"dynamic navigation obstacle")
	var waypoint: Vector3 = game.ai_navigation.next_waypoint(Vector3(10,0,10),Vector3(10,0,15))
	check(waypoint!=Vector3(10,0,15),"path detours around new wall")
	game.defenses.hurt(0,20)
	game.player.position = Vector3(10,0,11)
	check(game.defenses.repair(game.player.position) and game.defenses.entries[0].hp==100,"repair localized structure")
	check(game.defenses.build(2,Vector3(13,0,11),1),"place gate")
	game.player.position = Vector3(12,0,11)
	check(game.defenses.toggle_gate(game.player.position),"gate opens")
	check(game.defenses.entries[1].open,"gate state")
	s.jobs[0] = 3
	game.companions.policy = 0
	game.companions.decide(game.companions.members[0],0)
	check(game.companions.members[0].action=="Defender","individual base job")
	check(game.save_checkpoint(),"save extended state")
	var saved = Checkpoint.read(game.checkpoint_path)
	check(saved.has("survival") and saved.defenses.size()==2,"persistent construction and inventory")
	var legacy = saved.duplicate(true)
	legacy.erase("survival")
	legacy.erase("defenses")
	check(Checkpoint.valid(legacy),"legacy saves supported")
	var clone = Survival.new()
	check(clone.restore(saved.survival) and clone.snapshot()==saved.survival,"inventory roundtrip")
	game.defenses.hurt(0,1000)
	check(game.defenses.entries.size()==1,"destroy structure")
	s.hunger = 0
	s.auto_supply = false
	var hp = game.player_hp
	s.step(game,10.0)
	check(game.player_hp<hp,"starvation affects health")
	Checkpoint.erase(game.checkpoint_path)
	game.queue_free()
	await process_frame
	print("Survival integration: %d checks, %d failures" % [checks,failures])
	quit(0 if failures==0 else 1)
