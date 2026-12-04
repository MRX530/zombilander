extends SceneTree
const AnimalBehavior = preload("res://scripts/open_world/wildlife/animal_behavior.gd")
const Strategy = preload("res://scripts/open_world/factions/collective_strategy.gd")
const Jobs = preload("res://scripts/open_world/survivors/survivor_jobs.gd")
const Cooperation = preload("res://scripts/open_world/survivors/survivor_cooperation.gd")
const Tactics = preload("res://scripts/open_world/survivors/survivor_tactics.gd")
const Utility = preload("res://scripts/open_world/survivors/survivor_utility.gd")
const HumanSenses = preload("res://scripts/open_world/perception/human_senses.gd")
const Scheduler = preload("res://scripts/open_world/survivors/decision_scheduler.gd")
const EntityIndex = preload("res://scripts/open_world/perception/entity_index.gd")
const Traits = preload("res://scripts/open_world/survivors/survivor_traits.gd")
const Needs = preload("res://scripts/open_world/survivors/needs.gd")
const Decisions = preload("res://scripts/open_world/survivors/survivor_decisions.gd")
const Supplies = preload("res://scripts/open_world/survivors/supply_sites.gd")
const Humans = preload("res://scripts/open_world/survivors/survivor_population.gd")
const WorldModel = preload("res://scripts/open_world/chunk_world.gd")
const Routes = preload("res://scripts/open_world/navigation/local_routes.gd")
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
	check(AnimalBehavior.speed("dog","flee")>AnimalBehavior.speed("pig","flee"),"species movement speeds differ")
	check(AnimalBehavior.routine("chicken","c",Vector2.ZERO,1,23.0).state=="idle","chickens rest at night")
	var blocked: Callable = func(_a: Vector2,_b: Vector2) -> bool: return false
	check(not AnimalBehavior.perceive(Vector2.ZERO,Vector2(5,0),7.0,blocked),"animal distant sight respects obstacles")
	var escape: Vector2 = AnimalBehavior.choose_escape(Vector2.ZERO,Vector2(2,0),Vector2.ZERO,Callable(),Callable())
	check(escape.x<0.0,"animal escapes away from danger")
	var strategy = Strategy.new()
	var resident: Dictionary = Traits.create(7,"resident",Vector2.ZERO,Vector2.ZERO,"team")
	resident.food = 0
	resident.water = 0
	resident["faction"] = "f"
	var collective_stock = Supplies.new()
	collective_stock.active["home"] = {"position":Vector2.ZERO}
	collective_stock.stores["home"] = {"food":5,"water":0}
	var assignment: Dictionary = {"settlement":"s","building":"home","home":Vector2.ZERO}
	strategy.step({"resident":resident},{"resident":assignment},collective_stock,{},2.0)
	check(strategy.for_actor(resident,assignment).priority=="water","collective water shortage priority")
	strategy.step({"resident":resident},{"resident":assignment},collective_stock,{"resident":{"position":Vector2(5,0)}},2.0)
	check(strategy.for_actor(resident,assignment).priority=="defense","direct reports prioritize defense")
	strategy.step({}, {},collective_stock,{},2.0)
	check(strategy.plans.is_empty(),"unloaded group plans cleared")
	var jobs = Jobs.new()
	var worker: Dictionary = Traits.create(7,"worker_test",Vector2.ZERO,Vector2.ZERO,"team")
	worker.hp = 100.0
	worker.fatigue = 10.0
	worker.hunger = 10.0
	worker.thirst = 10.0
	worker.food = 2
	worker.water = 1
	var depot = Supplies.new()
	depot.active["home"] = {"position":Vector2.ZERO}
	depot.stores["home"] = {"food":0,"water":4}
	var work: Dictionary = jobs.choose(worker,{"job":"worker","building":"home"},depot,{},12.0)
	check(work.task=="deliver" and jobs.deliver(worker,work,depot),"worker transfers surplus to home")
	check(worker.food==1 and depot.stores.home.food==1,"delivery conserves goods")
	check(not jobs.deliver(worker,work,depot),"personal reserve protected")
	check(depot.nearest(Vector2.ZERO,"food","home")=="","source excludes destination")
	var cooperation = Cooperation.new()
	var team = Humans.new(7)
	var witness: Dictionary = Traits.create(7,"witness",Vector2.ZERO,Vector2.ZERO,"team")
	var medic: Dictionary = Traits.create(7,"medic",Vector2(2,0),Vector2.ZERO,"team")
	var stranger: Dictionary = Traits.create(7,"stranger",Vector2(3,0),Vector2.ZERO,"other")
	team.active = {"witness":witness,"medic":medic,"stranger":stranger}
	team.entity_index.rebuild(team.active)
	cooperation.begin(team.active,0.05)
	cooperation.publish(witness,{"id":"z","position":Vector2(4,0)})
	var alert: Dictionary = cooperation.receive(medic,team.active,team.entity_index,team.factions.diplomacy,Callable())
	check(alert.get("shared",false) and not alert.has("id"),"ally receives non-target threat report")
	check(cooperation.receive(stranger,team.active,team.entity_index,team.factions.diplomacy,Callable()).is_empty(),"unaffiliated stranger receives no report")
	witness.hp = 40.0
	check(cooperation.patient(medic,team.active,team.entity_index,team.factions.diplomacy).get("patient","")=="witness","medic selects injured ally")
	cooperation.claim("witness","medic")
	check(cooperation.claims.has("witness"),"patient reserved")
	cooperation.begin(team.active,2.1)
	check(cooperation.reports.is_empty() and cooperation.claims.is_empty(),"reports and claims expire")
	var subject: Dictionary = Traits.create(7,"utility",Vector2.ZERO,Vector2.ZERO,"group")
	var foes: Array[Vector2] = [Vector2(2,0),Vector2(3,1),Vector2(3,-1)]
	subject.hp = 100.0
	subject.fatigue = 10.0
	subject.courage = 0.9
	subject.skill = 0.8
	check(Tactics.choose(subject,foes[0],foes,0.0,Callable(),Callable()).task=="flee","outnumbered survivor retreats")
	var single: Array[Vector2] = [foes[0]]
	check(Tactics.choose(subject,foes[0],single,1.0,Callable(),Callable()).task=="fight","supported healthy survivor fights")
	subject.hp = 20.0
	check(Tactics.choose(subject,foes[0],single,3.0,Callable(),Callable()).task=="flee","severe injury forces retreat")
	subject.hp = 100.0
	var stock = Supplies.new()
	stock.active["food_site"] = {"position":Vector2(2,0)}
	stock.stores["food_site"] = {"food":2,"water":0}
	subject.food = 0
	subject.water = 1
	subject.hunger = 96.0
	subject.thirst = 10.0
	subject.fatigue = 20.0
	check(Utility.choose(subject,Vector2.INF,0,stock,{},12.0,{}).task=="scavenge","urgent hunger outweighs routine")
	subject.fatigue = 95.0
	check(Utility.choose(subject,Vector2.INF,0,stock,{},12.0,{}).task=="rest","critical fatigue override")
	subject.courage = 0.1
	check(Utility.choose(subject,Vector2(1,0),0,stock,{},12.0,{}).task=="flee","live threat overrides routine utility")
	var options: Array[Dictionary] = [{"task":"rest","utility":0.55},{"task":"patrol","utility":0.60}]
	check(Utility.select(options,{"task":"rest"}).task=="rest","small score change retains intent")
	stock.stores["food_site"].food = 0
	subject.fatigue = 15.0
	check(Utility.choose(subject,Vector2.INF,0,stock,{},12.0,{}).task!="scavenge","depleted supply excluded")
	var senses = HumanSenses.new()
	var open: Callable = func(_a: Vector2,_b: Vector2) -> bool: return true
	var wall: Callable = func(_a: Vector2,_b: Vector2) -> bool: return false
	check(HumanSenses.sees(Vector2.ZERO,Vector2(5,0),Vector2.RIGHT,open),"human sees forward")
	check(not HumanSenses.sees(Vector2.ZERO,Vector2(5,0),Vector2.RIGHT,wall),"wall blocks human sight")
	check(not HumanSenses.sees(Vector2.ZERO,Vector2(-5,0),Vector2.RIGHT,open),"rear distant target not detected")
	check(HumanSenses.sees(Vector2.ZERO,Vector2(-2,0),Vector2.RIGHT,open),"close awareness behind")
	var seen: Dictionary = senses.observe("a",{"id":"z","position":Vector2(5,0)},0.05)
	check(seen.id=="z","live threat retained")
	var remembered: Dictionary = senses.observe("a",{},0.5)
	check(remembered.remembered and not remembered.has("id") and remembered.position==Vector2(5,0),"last known position cannot be attacked")
	check(senses.observe("a",{},3.0).is_empty(),"memory expires")
	var scheduler = Scheduler.new()
	var ids: Array = ["a","b","c","d","e","f","g","h","i","j"]
	scheduler.begin(ids,0.05)
	for id in ids:
		check(scheduler.should_plan(id,false),"first plan immediate")
		scheduler.remember(id,{"task":"patrol","goal":Vector2.ZERO})
	scheduler.begin(ids,0.05)
	check(not scheduler.should_plan("a",false),"routine plan cached")
	check(scheduler.should_plan("a",true),"urgent plan bypasses budget")
	var refreshed: Dictionary = {}
	for tick in range(25):
		scheduler.begin(ids,0.05)
		for id in ids:
			if scheduler.should_plan(id,false):
				refreshed[id] = true
				scheduler.remember(id,{"task":"patrol","goal":Vector2.ZERO})
		check(scheduler.used<=scheduler.limit,"routine planning budget")
	check(refreshed.size()==ids.size(),"all actors eventually refreshed")
	scheduler.begin(["a"],0.05)
	check(scheduler.plans.size()==1,"unloaded actor plans removed")
	var tactical_scheduler = Scheduler.new()
	tactical_scheduler.begin(["a"],0.05)
	check(tactical_scheduler.should_plan_tactical("a",false,"zombie:z:ready"),"new threat plans immediately")
	tactical_scheduler.remember("a",{"task":"fight","goal":Vector2.RIGHT})
	tactical_scheduler.begin(["a"],0.05)
	check(not tactical_scheduler.should_plan_tactical("a",false,"zombie:z:ready"),"unchanged threat reuses decision")
	check(tactical_scheduler.should_plan_tactical("a",false,"zombie:z:weak"),"critical health transition reacts immediately")
	tactical_scheduler.remember("a",{"task":"flee","goal":Vector2.LEFT})
	tactical_scheduler.begin(["a"],0.05)
	check(tactical_scheduler.should_plan_tactical("a",false,"zombie:other:weak"),"changed target bypasses cache")
	tactical_scheduler.remember("a",{"task":"flee","goal":Vector2.LEFT})
	tactical_scheduler.begin(["a"],0.2)
	check(tactical_scheduler.should_plan_tactical("a",false,"zombie:other:weak"),"persistent threat reassessed within tactical period")
	tactical_scheduler.remember("a",{"task":"flee","goal":Vector2.LEFT})
	check(tactical_scheduler.should_plan_tactical("a",false,""),"loss of threat replans immediately")
	var navigation = Routes.new()
	navigation.obstacles.append(Rect2(2,-2,2,4))
	navigation.obstacles.append(Rect2(5,-4,2,4))
	navigation.rebuild_index()
	# Compare optimized queries to brute-force exact geometry across cell
	# boundaries, negative coordinates and long-path fallback.
	var rng = RandomNumberGenerator.new()
	rng.seed = 808
	for i in range(500):
		var a = Vector2(rng.randf_range(-16,16),rng.randf_range(-16,16))
		var b = a+Vector2(rng.randf_range(-12,12),rng.randf_range(-12,12))
		if i%20==0: b = a+Vector2(200,200)
		var expected_clear: bool = true
		var expected_blocked: bool = false
		for rect in navigation.obstacles:
			if navigation.segment_hits(a,b,rect): expected_clear = false
			if rect.has_point(a): expected_blocked = true
		check(navigation.clear_line(a,b)==expected_clear and navigation.blocked_point(a)==expected_blocked,"indexed geometry agrees with brute force")
	var path: Array[Vector2] = navigation.build_route(Vector2.ZERO,Vector2(9,0))
	check(not path.is_empty() and path[-1]==Vector2(9,0),"multi-obstacle route reaches goal")
	var previous: Vector2 = Vector2.ZERO
	for point in path:
		check(navigation.clear_line(previous,point),"every route segment collision free")
		previous = point
	navigation.begin_tick()
	var navigator: Dictionary = {"id":"navigator"}
	var next: Vector2 = navigation.advance(Vector2.ZERO,Vector2(9,0),navigator,0.1)
	navigation.advance(next,Vector2(9,0),navigator,0.1)
	check(navigation.route_builds==1 and navigation.route_hits>=1,"route reused across movement")
	var built_before_move: int = navigation.route_builds
	var retarget: Vector2 = navigation.advanced_waypoint(next,Vector2(9,1.25),navigator)
	check(navigation.moving_goals>0 and navigation.route_builds==built_before_move and navigation.clear_line(next,retarget),"moving endpoint reuses a verified path prefix")
	navigation.rebuild_index()
	check(navigation.invalidated_entries>0,"cache invalidation counted separately")
	check(navigation.route_cache.is_empty(),"obstacle changes invalidate cached routes")
	# An impossible endpoint must not starve valid routes from other actors.
	navigation.begin_tick()
	var before_builds: int = navigation.route_builds
	var before_failures: int = navigation.route_failures
	var before_budget: int = navigation.planning_budget
	for i in range(12):
		var blocked_actor: Dictionary = {"id":"blocked_%d" % i}
		var approach: Vector2 = navigation.advance(Vector2.ZERO,Vector2(3,0),blocked_actor,0.1)
		check(not navigation.blocked_point(approach),"blocked endpoint approach remains outside obstacle")
	check(navigation.route_builds==before_builds and navigation.route_failures==before_failures and navigation.planning_budget==before_budget,"blocked endpoints do not waste route budget")
	check(navigation.blocked_goals>=12,"blocked requests classified without graph searches")
	var valid_actor: Dictionary = {"id":"valid_after_blocked"}
	navigation.advance(Vector2.ZERO,Vector2(9,0),valid_actor,0.1)
	check(navigation.route_builds==before_builds+1,"valid route still receives budget")
	# Simulate a failed search around a dense obstacle cluster. Small target
	# movement must not immediately discard the negative cache.
	var empty_path: Array[Vector2] = []
	navigation.route_cache["human:retry"] = {"path":empty_path,"start":Vector2.ZERO,"goal":Vector2(9,0),"revision":navigation.revision,"last":navigation.route_clock,"retry":navigation.route_clock+10}
	var retry_actor: Dictionary = {"id":"retry"}
	var previous_builds: int = navigation.route_builds
	navigation.advanced_waypoint(Vector2.ZERO,Vector2(10,0),retry_actor)
	check(navigation.route_builds==previous_builds,"moving goal respects failed route backoff")
	var index = EntityIndex.new()
	index.put("far",Vector2(20,0))
	index.put("first",Vector2(-1,0))
	index.put("edge",Vector2(5,0))
	check(index.query(Vector2.ZERO,5.0)==["first","edge"],"index radius, negative coordinates and stable ordering")
	index.put("far",Vector2(2,0))
	check(index.query(Vector2.ZERO,5.0)==["far","first","edge"],"moving index entry preserves order")
	index.remove("first")
	index.put("edge",Vector2(30,0))
	check(index.query(Vector2.ZERO,5.0)==["far"],"removed and relocated entries excluded")
	var a: Dictionary = Traits.create(7,"a",Vector2(3,3),Vector2(3,3),"g")
	var b: Dictionary = Traits.create(7,"b",Vector2(4,3),Vector2(3,3),"g")
	check(a==Traits.create(7,"a",Vector2(3,3),Vector2(3,3),"g") and a!=b,"seeded traits")
	a.hunger = 60.0
	a.thirst = 60.0
	Needs.consume(a)
	check(a.food==0 and a.water==0 and a.hunger==15.0 and a.thirst==15.0,"consumption")
	Needs.advance(a,2.0)
	check(a.hunger>15.0 and a.thirst>15.0,"needs increase")
	a.fatigue = 80.0
	var supplies = Supplies.new()
	check(Decisions.choose(a,Vector2.INF,0,supplies).task=="rest","rest priority")
	Needs.rest(a,2.0)
	check(a.fatigue<80.0,"rest reduces fatigue")
	a.fatigue = 10.0
	a.courage = 0.1
	check(Decisions.choose(a,Vector2(4,3),0,supplies).task=="flee","low courage flees")
	a.courage = 0.8
	check(Decisions.choose(a,Vector2(4,3),1,supplies).task=="fight","brave defender fights")
	a.generosity = 0.8
	a.water = 2
	b.water = 0
	check(Decisions.can_share(a,b),"eligible nearby transfer")
	check(Decisions.share(a,b) and a.water==1 and b.water==1,"conservative resource sharing")
	a.food = 0
	check(not Decisions.can_share(a,b),"no redundant share when no surplus")
	a.role = "medic"
	b.hp = 50.0
	check(Decisions.aid(a,b) and b.hp>50.0,"medical aid")
	supplies.stores["site"] = {"food":1,"water":0}
	supplies.active["site"] = {"position":Vector2(3,3)}
	a.food = 0
	a.hunger = 90.0
	a.thirst = 10.0
	check(Decisions.choose(a,Vector2.INF,0,supplies).task=="scavenge","resource goal")
	check(supplies.take("site","food") and not supplies.take("site","food"),"finite supply")
	var world = WorldModel.new(194,1)
	world.stream(Vector2.ZERO,9)
	for cell in world.active:
		world.active[cell].zombies.clear()
		world.dirty[cell] = true
	var humans = Humans.new(194)
	humans.sync(world,world.active)
	humans.active.clear()
	a.position = Vector2(3,3)
	a.home = a.position
	a.hp = 100.0
	a.task = "patrol"
	a.goal = Vector2(6,3)
	a.food = 1
	a.water = 1
	a.hunger = 10.0
	a.cooldown = 0.0
	humans.active["a"] = a
	var routes = Routes.new()
	var context: Dictionary = {"target":Vector2.INF,"line_clear":routes.clear_line,"steer":routes.advance}
	humans.step(world,world.active,context,0.2)
	check(a.position.x>3.0 and not world.sounds.is_empty(),"autonomous movement and activity noise")
	var pos: Vector2 = a.position
	var zombie: Dictionary = {"position":pos+Vector2(0.9,0),"target":pos,"memory":0.0,"hp":60.0}
	world.active[Vector2i.ZERO].zombies["test"] = zombie
	context["humans"] = humans.targets()
	world.step(0.1,context)
	for i in range(4): world.step(0.11,context)
	check(world.simulation.human_damage.get("a",0.0)>0.0 and world.simulation.damage_dealt==0.0,"zombie attacks survivor without player")
	humans.hurt("a",float(world.simulation.human_damage.get("a",0.0)))
	check(a.hp<100.0,"survivor receives damage")
	var before_hit: float = zombie.hp
	humans.step(world,world.active,context,0.1)
	check(zombie.hp==before_hit,"no damage before windup")
	for i in range(4): humans.step(world,world.active,context,0.1)
	check(zombie.hp<before_hit and zombie.hp>=44.0 and world.active[Vector2i.ZERO].zombies.has("test"),"one NPC swing cannot kill a full health zombie")
	var after_hit: float = zombie.hp
	humans.step(world,world.active,context,0.1)
	check(zombie.hp==after_hit,"no repeated damage during recovery")
	var saved: Dictionary = humans.snapshot()
	check(saved.active.has("a"),"survivor snapshot includes state")
	humans.sync(world,{})
	check(not humans.active.has("a"),"unloaded survivor sleeps")
	humans.sync(world,world.active)
	check(humans.active.has("a"),"survivor persists across streaming")
	humans.hurt("a",1000.0)
	humans.sync(world,{})
	humans.sync(world,world.active)
	check(not humans.active.has("a"),"dead survivor does not respawn")
	print("Open world survivors: %d checks, %d failures" % [checks,failures])
	quit(0 if failures==0 else 1)
