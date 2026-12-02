extends SceneTree
const Factions = preload("res://scripts/open_world/factions/faction_system.gd")
const Traits = preload("res://scripts/open_world/survivors/survivor_traits.gd")
const Humans = preload("res://scripts/open_world/survivors/survivor_population.gd")
const WorldModel = preload("res://scripts/open_world/chunk_world.gd")
const Routes = preload("res://scripts/open_world/navigation/local_routes.gd")
const Barter = preload("res://scripts/open_world/factions/barter.gd")
const Conflict = preload("res://scripts/open_world/factions/conflict.gd")
var checks: int = 0
var failures: int = 0
func check(ok: bool,label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+label)
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var system = Factions.new(194)
	var a: Dictionary = Traits.create(194,"a",Vector2(4,4),Vector2(4,4),"a")
	var b: Dictionary = Traits.create(194,"b",Vector2(5,4),Vector2(132,4),"b")
	system.register(a)
	system.register(b)
	var af: String = a.faction
	var bf: String = b.faction
	check(af!=bf and system.membership.count(af)==1,"distinct stable membership")
	a.position = Vector2(140,4)
	system.register(a)
	check(a.faction==af,"migration does not change allegiance")
	a.position = Vector2(4,4)
	check(system.territory.owners[Vector2i.ZERO]==af and system.territory.owners[Vector2i(4,0)]==bf,"home claims")
	check(not system.territory.claim(Vector2i.ZERO,bf),"no overwrite without capture")
	check(system.diplomacy.score(af,bf)==0.0,"neutral start")
	a.food = 2
	a.water = 0
	b.food = 0
	b.water = 2
	var actors: Dictionary = {"a":a,"b":b}
	check(not system.trade_goal(a,actors).is_empty(),"complementary trade goal")
	system.step(actors,4.0)
	check(a.food==1 and a.water==1 and b.food==1 and b.water==1 and system.trade_count==1,"barter conserves resources")
	check(system.diplomacy.score(bf,af)==5.0,"trade improves symmetric trust")
	b.water = 0
	b.thirst = 90.0
	check(Conflict.pressure(a,b,system.territory)<0.0,"scarcity on rival territory produces pressure")
	for i in range(5): system.step(actors,4.0)
	check(system.diplomacy.hostile(af,bf),"sustained pressure causes hostility")
	check(system.nearest_enemy(a,actors).id=="b","enemy selection")
	var alone: Dictionary = {"b":b}
	for i in range(16): system.territory.update(alone,1.0,system.diplomacy.hostile)
	check(system.territory.owners[Vector2i.ZERO]==bf,"capture requires occupation")
	check(system.snapshot().members.has("a"),"snapshot includes membership")
	var world = WorldModel.new(194,1)
	world.stream(Vector2.ZERO,9)
	for cell in world.active: world.active[cell].zombies.clear()
	var humans = Humans.new(194)
	humans.sync(world,world.active)
	humans.active.clear()
	a.position = Vector2(4,4)
	b.position = Vector2(5,4)
	a.hp = 100.0
	b.hp = 100.0
	a.fatigue = 0.0
	b.fatigue = 0.0
	a.courage = 1.0
	b.courage = 1.0
	a.cooldown = 0.0
	b.cooldown = 0.0
	humans.active["a"] = a
	humans.active["b"] = b
	humans.factions.register(a)
	humans.factions.register(b)
	humans.factions.diplomacy.adjust(a.faction,b.faction,-60.0)
	var routes = Routes.new()
	var context: Dictionary = {"line_clear":routes.clear_line,"steer":routes.advance}
	humans.step(world,world.active,context,0.2)
	check(a.hp==100.0 and b.hp==100.0 and humans.attacks.size()==2,"mutual attacks prepare before damage")
	for i in range(2): humans.step(world,world.active,context,0.2)
	check(a.hp<100.0 and b.hp<100.0 and humans.factions.conflict_hits==2,"mutual hostile damage")
	check(not world.sounds.is_empty(),"human conflict creates noise")
	humans.sync(world,{})
	humans.sync(world,world.active)
	check(humans.active.has("a") and humans.active["a"].faction==af,"faction survives unload")
	humans.hurt("a",1000.0)
	check(not humans.factions.membership.members.has("a"),"death removes membership")
	print("Open world factions: %d checks, %d failures" % [checks,failures])
	quit(0 if failures==0 else 1)
