extends SceneTree
const SiteHistory = preload("res://scripts/open_world/generation/site_history.gd")
const Roster = preload("res://scripts/open_world/survivors/settlement_residents.gd")
const Humans = preload("res://scripts/open_world/survivors/survivor_population.gd")
const World = preload("res://scripts/open_world/chunk_world.gd")
const Traits = preload("res://scripts/open_world/survivors/survivor_traits.gd")
const Utility = preload("res://scripts/open_world/survivors/survivor_utility.gd")
const Decisions = preload("res://scripts/open_world/survivors/survivor_decisions.gd")
const Clock = preload("res://scripts/open_world/simulation/world_clock.gd")
const Sim = preload("res://scripts/open_world/simulation/global_simulation.gd")
const Survival = preload("res://scripts/open_world/survival/player_survival.gd")
const Session = preload("res://scripts/open_world/persistence/session_snapshot.gd")
const Codec = preload("res://scripts/open_world/persistence/save_codec.gd")
const Supplies = preload("res://scripts/open_world/survivors/supply_sites.gd")
var failures: int = 0
var checks: int = 0
func check(ok: bool,label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+label)
func _initialize() -> void:
	call_deferred("run")

func fresh_population(revision: int) -> int:
	var world = World.new(194,2,64)
	world.profile.population_revision = revision
	var humans = Humans.new(194,world.profile)
	for x in range(-4,5):
		for y in range(-4,5):
			world.load_cell(Vector2i(x,y))
	humans.sync(world,world.active)
	while not humans.pending_cells.is_empty():
		humans.process_pending(world,world.active,1)
	return humans.active.size()

func run() -> void:
	var previous := fresh_population(1)
	var current := fresh_population(2)
	check(current>0 and current<previous,"new finite sectors have fewer survivors")
	var sparse := fresh_population(3)
	check(sparse>0 and sparse<current,"INT14 population decreases actual actors, not just visuals")
	print("Density near spawn, 81 cells: %d -> %d -> %d survivors" % [previous,current,sparse])
	var access = Supplies.new()
	access.active["door"] = {"position":Vector2(0,1.25),"threshold":Vector2.ZERO,"front":Vector2.DOWN,"architecture":{"door":Vector2(1.0,2.0)}}
	check(access.entry_nearby(Vector2(0,2.8))=="door" and access.entry_nearby(Vector2(0,-0.4))=="" and access.entry_nearby(Vector2(2.5,0.5))=="","facade access rejects rear and side walls")
	var abandoned: Dictionary = {"food":4,"water":4,"cloth":3,"antiseptic":2,"fuel":2,"scrap":3}
	SiteHistory.initial_stock(abandoned,"ransacked","house")
	check(abandoned.food==1 and abandoned.water==1 and abandoned.scrap==3,"ransacked site has scarce consumables")
	check(SiteHistory.describe(194,"building:1:2:0","house")==SiteHistory.describe(194,"building:1:2:0","house"),"site history stable")
	var remote_world = World.new(194,2,64)
	var remote_humans = Humans.new(194,remote_world.profile)
	var remote_cell := Vector2i(12,12)
	check(remote_humans.seed_remote(remote_world,remote_cell) and remote_world.changed.has(remote_cell) and not remote_world.active.has(remote_cell) and remote_humans.visited.has(remote_cell),"unseen sector initialized without scene or player")
	check(not remote_humans.seed_remote(remote_world,remote_cell),"remote population never reseeded")
	var policy = preload("res://scripts/open_world/survivors/population_policy.gd")
	var sleeper: Dictionary = Traits.create(194,"human:0:0:0",Vector2.ZERO,Vector2.ZERO,"group:test")
	sleeper.role = "worker"
	sleeper.fatigue = 80.0
	check(policy.wants_shelter(sleeper,22.0),"tired survivor wants shelter independently of player")
	sleeper["sheltered_site"] = "building:0:0:0"
	remote_humans.active[sleeper.id] = sleeper
	check(remote_humans.targets().is_empty(),"sheltered survivor is not an exterior target")

	var roster = Roster.new(194)
	var same = Roster.new(194)
	var other = Roster.new(195)
	var ids: Array[String] = []
	var unique: Dictionary = {}
	var varied: bool = false
	var valid: bool = true
	var sample: Dictionary = {}
	var sample_id: String = ""
	for x in range(-3,4):
		for y in range(-3,4):
			var id: String = "settlement:junction:%d:%d" % [x,y]
			var descriptor: Dictionary = roster.catalog.describe(id)
			if descriptor.is_empty(): continue
			ids.append(id)
			var plan: Dictionary = roster.plan(id)
			if plan!=same.plan(id) or plan.size()>Roster.MAX_RESIDENTS: valid = false
			if plan!=other.plan(id): varied = true
			var counts: Dictionary = {}
			for actor in plan:
				var r: Dictionary = plan[actor]
				if unique.has(actor) or r.settlement!=id or roster.assignment(actor)!=r: valid = false
				unique[actor] = true
				counts[r.building] = int(counts.get(r.building,0))+1
				if r.job not in ["scavenger","guard","medic","worker","merchant"]: valid = false
			for cell in descriptor.cells:
				for building in roster.catalog.layout.describe(cell):
					if building.id not in descriptor.building_ids: continue
					var n: int = int(counts.get(building.id,0))
					if n>3 or (building.kind!="house" and n>1): valid = false
					for actor in plan:
						if plan[actor].building==building.id and plan[actor].home!=Supplies.entrance(building): valid = false
						if plan[actor].building==building.id and (plan[actor].job=="merchant")!=(building.kind=="shop"): valid = false
					if building.kind=="shop" and n!=1 and plan.size()<Roster.MAX_RESIDENTS: valid = false
					if building.kind=="house" and n<1 and plan.size()<Roster.MAX_RESIDENTS: valid = false
			if sample.is_empty() and not plan.is_empty():
				sample = plan
				sample_id = id
	check(valid and not unique.is_empty() and varied,"deterministic exclusive roster, occupations, house/shop quotas and settlement cap")
	ids.reverse()
	for id in ids: check(roster.plan(id)==same.plan(id),"reverse discovery order "+id)
	if sample.is_empty():
		check(false,"resident sample")
		quit(1)
		return
	var world = World.new(194,2)
	var reverse_world = World.new(194,2)
	var humans = Humans.new(194)
	var reverse_humans = Humans.new(194)
	var cells: Array[Vector2i] = []
	cells.assign(roster.catalog.describe(sample_id).cells)
	for cell in cells: world.load_cell(cell)
	cells.reverse()
	for cell in cells: reverse_world.load_cell(cell)
	humans.sync(world,world.active)
	reverse_humans.sync(reverse_world,reverse_world.active)
	for i in range(100):
		if not humans.pending_cells.is_empty(): humans.process_pending(world,world.active,1)
		if not reverse_humans.pending_cells.is_empty(): reverse_humans.process_pending(reverse_world,reverse_world.active,1)
	check(humans.pending_cells.is_empty() and reverse_humans.pending_cells.is_empty(),"bounded streaming work completes")
	check(humans.residents_of(sample_id)==reverse_humans.residents_of(sample_id) and humans.residents_of(sample_id).size()==sample.size(),"same initial roster regardless of chunk order")
	var resident_id: String = str(sample.keys()[0])
	check(humans.active.has(resident_id) and humans.settlement_of(resident_id)==sample_id and humans.job_of(resident_id)==sample[resident_id].job,"live resident APIs")
	var actor: Dictionary = humans.active[resident_id]
	check(actor.home==sample[resident_id].home,"home at building entrance")
	var clock = Clock.new()
	actor.fatigue = 0.0
	actor.hunger = 0.0
	actor.thirst = 0.0
	actor.food = 2
	actor.water = 2
	actor.task = "patrol"
	var r: Dictionary = sample[resident_id].duplicate(true)
	r.job = "merchant"
	var day: Dictionary = Decisions.choose(actor,Vector2.INF,0,humans.supplies,r,clock.hour())
	clock.seconds = 700
	var evening: Dictionary = Decisions.choose(actor,Vector2.INF,0,humans.supplies,r,clock.hour())
	clock.seconds = 800
	var night: Dictionary = Decisions.choose(actor,Vector2.INF,0,humans.supplies,r,clock.hour())
	check(day.task=="patrol" and evening.goal==r.home and night.task=="rest","day, evening and night schedules")
	r.job = "guard"
	check(Decisions.choose(actor,Vector2.INF,0,humans.supplies,r,clock.hour()).task=="patrol","night guard patrol")
	# The weighted production decision path follows the same shift as the
	# regular simulation path, including departure and the trip back.
	r.job = "merchant"
	var work: Vector2 = r.home+Vector2(2.6,0)
	humans.supplies.active[r.building]["work_position"] = work
	check(Utility.choose(actor,Vector2.INF,0,humans.supplies,r,10.0,{}).goal==work,"worker walks to the daytime frontage")
	check(Utility.choose(actor,Vector2.INF,0,humans.supplies,r,19.0,{}).task=="return_home","weighted decisions return at dusk")
	check(Utility.choose(actor,Vector2.INF,0,humans.supplies,r,22.0,{}).task=="rest","weighted decisions rest overnight")
	check(humans.jobs.choose(actor,r,humans.supplies,{"task":"trade","goal":work},19.0).is_empty(),"trade cannot override the trip home")
	var patrol: Dictionary = Utility.choose(actor,Vector2.INF,0,humans.supplies,r.merged({"job":"guard"},true),22.0,{})
	check(patrol.task=="patrol" and r.home.distance_to(patrol.goal)<9.0,"night watch stays near its post")
	var fixture = World.new(194,1)
	fixture.load_cell(Vector2i.ZERO)
	fixture.active[Vector2i.ZERO].zombies.clear()
	var local = Humans.new(194)
	var worker_id := "test:shift"
	var home := Vector2(12,12)
	var resident: Dictionary = r.merged({"home":home,"building":"test:site","job":"merchant"},true)
	var worker: Dictionary = actor.duplicate(true)
	worker.merge({"id":worker_id,"position":home,"home":home,"goal":home},true)
	local.active[worker_id] = worker
	local.resident_assignments[worker_id] = resident
	local.supplies.active[resident.building] = {"position":home,"work_position":home+Vector2(2.6,0)}
	local.step(fixture,fixture.active,{"hour":10.0,"utility_decisions":true,"functional_jobs":true},0.25)
	var departed: Vector2 = worker.position
	local.step(fixture,fixture.active,{"hour":19.0,"utility_decisions":true,"functional_jobs":true},0.25)
	check(departed.x>home.x and worker.position==home and worker.task=="return_home","live worker moves out and heads back on clock change")
	var start: int = humans.roster.builds
	for i in range(20): humans.sync(world,world.active)
	check(humans.roster.builds==start,"unchanged streaming set does not query catalog")
	humans.step(world,world.active,{"hour":12.0},0.05)
	check(humans.roster.builds==start,"normal simulation tick makes no roster queries")
	var saved: Dictionary = Session.capture(world,humans,Sim.new(),Survival.new(),Vector2.ZERO)
	var staged: Dictionary = Session.stage(Codec.decode(Codec.encode(saved)),2)
	check(not staged.is_empty(),"unchanged v1 session roundtrip")
	if not staged.is_empty():
		for cell in cells: staged.world.load_cell(cell)
		staged.humans.sync(staged.world,staged.world.active)
		for i in range(100):
			if not staged.humans.pending_cells.is_empty(): staged.humans.process_pending(staged.world,staged.world.active,1)
		check(staged.humans.residents_of(sample_id)==humans.residents_of(sample_id),"restored roster without persisted roster fields")
		check(staged.humans.active[resident_id].home==actor.home,"restored home")
	humans.hurt(resident_id,1000.0)
	humans.sync(world,{})
	humans.sync(world,world.active)
	for i in range(100):
		if not humans.pending_cells.is_empty(): humans.process_pending(world,world.active,1)
	check(not humans.active.has(resident_id) and not humans.residents_of(sample_id).has(resident_id),"no resident respawn")
	print("SET02 residents: %d checks, %d failures" % [checks,failures])
	quit(0 if failures==0 else 1)
