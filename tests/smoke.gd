extends SceneTree

const Rules = preload("res://scripts/rules.gd")
var failures: int = 0
var checks: int = 0

func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error("FAIL: "+label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	check(Rules.wave_count(1,1)==7,"first wave")
	check(Rules.wave_count(2,1)>Rules.wave_count(1,1),"progressive count")
	check(Rules.wave_count(1,2)>Rules.wave_count(1,0),"difficulty")
	check(Rules.wave_count(999,2)<=100,"cap")
	check(Rules.enemy_health(2,1)>Rules.enemy_health(1,1),"health")
	check(Rules.spawn_interval(100)>=0.48,"spawn interval")
	check(Rules.bat_damage(1)>Rules.bat_damage(0),"bat upgrade")
	check(ResourceLoader.exists("res://assets/models/survivor.glb"),"real survivor GLB")
	check(ResourceLoader.exists("res://assets/models/zombie.glb"),"real zombie GLB")
	var scene = load("res://scenes/arena.tscn") as PackedScene
	if scene==null:
		check(false,"arena load")
		quit(1)
		return
	var game = scene.instantiate()
	root.add_child(game)
	await process_frame
	game.set_physics_process(false)
	check(game.models_ready,"character integration")
	if not game.models_ready:
		quit(1)
		return
	game.start_game(1)
	check(game.phase==1,"day starts")
	check(game.pickups.size()==12,"resource budget")
	game.wood = 20
	game.metal = 20
	game.player.position = Vector3(12,0,12)
	check(not game.upgrade_house(),"remote upgrade rejected")
	game.player.position = Vector3(-5,0,2)
	check(game.upgrade_house(),"workbench house upgrade")
	check(game.house_max==195,"house durability")
	check(game.upgrade_bat(),"workbench bat upgrade")
	game.house_hp = 50
	check(game.repair_house(),"repair")
	check(game.house_hp==85,"repair amount")
	game.begin_night()
	check(game.pending==7,"night pending")
	game.spawn_enemy()
	check(game.enemies.size()==1,"zombie spawned")
	if game.enemies.size()==1:
		var enemy = game.enemies[0]
		enemy["node"].position = game.player.position+Vector3(0,0,-1.2)
		game.player.rotation = Vector3.ZERO
		enemy["hp"] = 1
		game.attack_clock = 0
		game.attack()
		check(game.enemies.is_empty(),"bat combat and removal")
	check(not game.upgrade_house(),"night upgrade blocked")
	game.pending = 0
	game.finish_wave()
	check(game.wave==2 and game.phase==1,"next day")
	game.set_paused(true)
	check(game.paused,"pause")
	game.set_paused(false)
	game.defeat()
	check(game.phase==3,"defeat")
	print("Alpha smoke: %d checks, %d failures" % [checks,failures])
	game.queue_free()
	await process_frame
	quit(0 if failures==0 else 1)
