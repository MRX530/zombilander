extends SceneTree
const Routes = preload("res://scripts/open_world/navigation/local_routes.gd")
const Tactics = preload("res://scripts/open_world/survivors/survivor_tactics.gd")
const World = preload("res://scripts/open_world/chunk_world.gd")
const Humans = preload("res://scripts/open_world/survivors/survivor_population.gd")
const Traits = preload("res://scripts/open_world/survivors/survivor_traits.gd")
const Sim = preload("res://scripts/open_world/simulation/global_simulation.gd")
const Supplies = preload("res://scripts/open_world/survivors/supply_sites.gd")
var failures: int = 0
var checks: int = 0
func _initialize() -> void: call_deferred("run")
func check(ok: bool,label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+label)
func run() -> void:
	var nav = Routes.new()
	nav.obstacles.append(Rect2(4,-2,4,4))
	nav.rebuild_index()
	var actor: Dictionary = {"id":"probe"}
	var p := Vector2.ZERO
	var travel: float = 0.0
	var safe: bool = true
	for i in range(300):
		nav.begin_tick()
		var next: Vector2 = nav.advance(p,Vector2(6,0),actor,0.1)
		safe = safe and nav.clear_line(p,next) and not nav.blocked_point(next)
		travel += p.distance_to(next)
		p = next
	check(safe and travel<4.0 and p.distance_to(Vector2(3.7,0))<0.05,"blocked endpoint stops at reachable edge without circling")
	check(nav.route_builds==0,"impossible goals do not consume graph budget")
	print("NPC_BLOCKED ",JSON.stringify({"travel_m":travel,"position":str(p),"safe":safe,"builds":nav.route_builds}))
	# Verify small moving-goal updates reuse a safe prefix and update its tail.
	nav.begin_tick()
	actor = {"id":"moving"}
	nav.advanced_waypoint(Vector2.ZERO,Vector2(10,0),actor)
	var built: int = nav.route_builds
	nav.advanced_waypoint(Vector2.ZERO,Vector2(10,0.3),actor)
	check(nav.route_cache["human:moving"].goal==Vector2(10,0.3) and nav.route_builds==built,"small moving goal updates cached tail")
	var human: Dictionary = {"position":Vector2.ZERO,"hp":10.0,"fatigue":90.0,"skill":0.2,"courage":0.2,"task":"flee"}
	var line: Callable = func(a: Vector2,b: Vector2) -> bool: return a.distance_to(b)<=2.0 and b.x<0.0
	var available: Callable = func(g: Vector2) -> bool: return g.length()<=2.0
	var enemies: Array[Vector2] = [Vector2(1,0)]
	var decision: Dictionary = Tactics.choose(human,Vector2(1,0),enemies,0.0,line,available)
	check(decision.task=="flee" and decision.goal!=human.position and available.call(decision.goal) and line.call(human.position,decision.goal),"short escape in confined area")
	var no_exit: Callable = func(_g: Vector2) -> bool: return false
	check(Tactics.choose(human,Vector2(1,0),enemies,0.0,line,no_exit).goal==human.position,"no escape does not cross unloaded sector")
	var world = World.new(194,0,64,World.Profile.TOWN_ID)
	var humans = Humans.new(194,world.profile)
	var sim = Sim.new()
	var cell := Vector2i.ZERO
	world.load_cell(cell)
	world.active[cell].zombies.clear()
	var building: Dictionary = world.active[cell].buildings[0] if not world.active[cell].buildings.is_empty() else {}
	# A real generated house is chosen from the existing world, not invented.
	for candidate in [Vector2i(1,0),Vector2i(2,0),Vector2i(-1,0)]:
		if not building.is_empty(): break
		cell = candidate
		world.load_cell(cell)
		world.active[cell].zombies.clear()
		for b in world.active[cell].buildings:
			if b.kind!="church":
				building = b
				break
	check(not building.is_empty(),"generated shelter available")
	if not building.is_empty():
		var at: Vector2 = Supplies.entrance(building)
		var a: Dictionary = Traits.create(194,"remote_probe",at,at,"test")
		a.task = "flee"
		a.role = "worker"
		a.hp = 100.0
		a.fatigue = 40.0
		a.hunger = 10.0
		a.thirst = 10.0
		a.food = 1
		a.water = 1
		a["home_site"] = building.id
		humans.supplies.stores[building.id] = {"food":3,"water":3}
		humans.factions.register(a)
		humans.dormant[cell] = {a.id:a}
		world.unload_cell(cell)
		# 20:00: no danger, safe home, stale flee must not block shelter.
		sim.remote.evolve(world,humans,cell,600,1.0,sim.journal)
		check(a.task=="rest" and a.get("sheltered_site","")==building.id,"remote stale flee clears and survivor shelters")
	print("NPC navigation: %d checks, %d failures" % [checks,failures])
	quit(0 if failures==0 else 1)
