extends SceneTree
const Arena = preload("res://scripts/arena.gd")
const Navigation = preload("res://scripts/navigation.gd")
const AINavigation = preload("res://scripts/ai_navigation.gd")
const EnemyBrain = preload("res://scripts/enemy_brain.gd")
const Factions = preload("res://scripts/factions.gd")
const Checkpoint = preload("res://scripts/checkpoint.gd")
var checks: int = 0
var failures: int = 0

func check(value: bool,label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error("FAIL: "+label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var scene = load("res://scenes/arena.tscn") as PackedScene
	var game = scene.instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.checkpoint_path = "user://ai-integration.cfg"
	Checkpoint.erase(game.checkpoint_path)
	if not game.models_ready:
		quit(1)
		return
	game.start_game(1)
	for i in range(8):
		await physics_frame
	var region = game.ai_navigation.region as NavigationRegion3D
	var map = region.get_navigation_map()
	check(map.is_valid() and NavigationServer3D.map_get_iteration_id(map)>0,"navigation map synchronized")
	# Force initial region/map synchronization before deterministic headless assertions.
	NavigationServer3D.map_force_update(map)
	var route = NavigationServer3D.map_get_path(map,Vector3(-9,0,-3),Vector3(9,0,-3),false)
	for attempt in range(120):
		if route.size()>=3: break
		await physics_frame
		route = NavigationServer3D.map_get_path(map,Vector3(-9,0,-3),Vector3(9,0,-3),false)
	print("Native route: ",route," region count: ",NavigationServer3D.map_get_regions(map).size())
	check(route.size()>=3 and route[-1].distance_to(Vector3(9,0,-3))<0.5,"native navigation path around house")
	var p = Vector3(-9,0,-3)
	var goal = Vector3(9,0,-3)
	var routing_state = {}
	var crossed = false
	for i in range(600):
		var waypoint: Vector3 = game.ai_navigation.steer(p,goal,routing_state,1.0/30.0)
		var next = AINavigation.move_safe(p,(waypoint-p).limit_length(4.0/30.0))
		if Navigation.blocked(p,next):
			crossed = true
		p = next
		if p.distance_to(goal)<0.4:
			break
	check(not crossed and p.distance_to(goal)<0.5,"cached path reaches goal without crossing wall")
	check(game.ai_navigation.navmesh_queries>0,"native mesh used by steering")
	var ally = game.companions.members[0]
	ally["node"].position = Vector3(-9,0,-3)
	game.companions.set_rally(Vector3(9,0,-3))
	for i in range(450):
		game.companions.step(1.0/30.0)
	check(ally["node"].position.distance_to(Vector3(7.5,0,-2))<1.3,"companion reaches commanded point around house")
	game.companions.policy = 4
	var before: Vector3 = ally["node"].position
	for i in range(180):
		game.companions.step(1.0/30.0)
	check(ally["action"]=="Patrullar" and ally["node"].position.distance_to(before)>2.0,"patrol moves autonomously")
	game.companions.policy = 5
	ally["hp"] = 20.0
	ally["node"].position = Arena.BENCH+Vector3(-1.8,0,0.9)
	game.companions.decide(ally,0)
	for i in range(180):
		game.companions.step(1.0/30.0)
	check(ally["action"]=="Retirarse" and ally["hp"]>40.0,"retreat and recovery")
	game.begin_night()
	game.spawn_enemy()
	var enemy = game.enemies[0]
	enemy["node"].position = Vector3(0,0,2)
	ally["node"].position = Vector3(-20,0,-20)
	game.player.position = Vector3(0,0,4)
	var target = EnemyBrain.choose(game,enemy,enemy["node"].position,0.1)
	check(target.actor==-1,"zombie detects visible survivor")
	game.player.position = Vector3(0,0,-7)
	target = EnemyBrain.choose(game,enemy,enemy["node"].position,0.1)
	check(target.actor==-3 and target.target.is_equal_approx(Vector3(0,0,4)),"zombie remembers last visible position")
	target = EnemyBrain.choose(game,enemy,enemy["node"].position,4.0)
	check(target.actor==-2,"expired memory returns to house")
	game.player.position = Vector3(12,0,12)
	ally["node"].position = Vector3(10,0,10)
	ally["hp"] = 100.0
	ally["morale"] = 100.0
	ally["cooldown"] = 0.0
	ally["recovering"] = false
	game.companions.policy = 0
	enemy["node"].position = Vector3(10,0,11.4)
	enemy["hp"] = 1.0
	game.companions.decide(ally,0)
	game.companions.step(0.05)
	check(game.enemies.is_empty(),"companion engages and kills target")
	var factions = Factions.new()
	factions.relations[0] = -50
	var random = RandomNumberGenerator.new()
	random.seed = 12
	var supplies = int(factions.groups[1].wood)
	factions.resolve_diplomacy(3,random)
	check(factions.groups[1].wood==supplies-3 and factions.bilateral(0,1)<-50,"hostile factions autonomously raid supplies")
	check(factions.territory_radius(0)>=3.0,"territorial influence radius")
	Checkpoint.erase(game.checkpoint_path)
	game.queue_free()
	await process_frame
	print("AI integration: %d checks, %d failures" % [checks,failures])
	quit(0 if failures==0 else 1)
