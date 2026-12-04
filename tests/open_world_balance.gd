extends SceneTree
const World = preload("res://scripts/open_world/chunk_world.gd")
const Humans = preload("res://scripts/open_world/survivors/survivor_population.gd")
const Sim = preload("res://scripts/open_world/simulation/global_simulation.gd")
const Needs = preload("res://scripts/open_world/survivors/needs.gd")
const Traits = preload("res://scripts/open_world/survivors/survivor_traits.gd")
const Player = preload("res://scripts/open_world/survival/player_survival.gd")
const Snapshot = preload("res://scripts/open_world/persistence/session_snapshot.gd")
var deaths: Dictionary = {}
var failures: int = 0
var initial_ids: Dictionary = {}
var previous_food: int = 0
var previous_water: int = 0
func check(ok: bool,label: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: "+label)
var last_seq: int = 0
func _initialize() -> void: call_deferred("run")
func report(world,humans,sim) -> void:
	var living: int = 0
	var hunger: float = 0.0
	var thirst: float = 0.0
	var critical: int = 0
	var water: int = 0
	var food: int = 0
	var personal_food: int = 0
	var personal_water: int = 0
	var sheltered: int = 0
	var seen: Dictionary = {}
	var valid: bool = true
	for cell in humans.dormant:
		for actor in humans.dormant[cell].values():
			living += 1
			valid = valid and not seen.has(actor.id) and (sim.clock.seconds==0 or initial_ids.has(actor.id))
			seen[actor.id] = true
			hunger += actor.hunger
			thirst += actor.thirst
			if actor.thirst>=90 or actor.hunger>=90: critical += 1
			personal_food += actor.food
			personal_water += actor.water
			if actor.has("sheltered_site"): sheltered += 1
	for s in humans.supplies.stores.values():
		water += s.get("water",0)
		food += s.get("food",0)
	if sim.clock.seconds==0: initial_ids = seen.duplicate()
	else: check(food+personal_food<=previous_food and water+personal_water<=previous_water,"finite food and water are not created")
	previous_food = food+personal_food
	previous_water = water+personal_water
	check(valid,"no duplicate or new human IDs in fixed cohort")
	check(not Snapshot.stage(Snapshot.capture(world,humans,sim,Player.new(),Vector2(16,16)),0).is_empty(),"snapshot roundtrip at "+str(sim.clock.seconds))
	print("BALANCE ",JSON.stringify({"tick":sim.clock.seconds,"known":world.state.known_cells.size(),"living":living,"critical":critical,"hunger_mean":hunger/maxi(1,living),"thirst_mean":thirst/maxi(1,living),"sheltered":sheltered,"food":food,"water":water,"personal_food":personal_food,"personal_water":personal_water,"deaths":deaths}))
func run() -> void:
	var a: Dictionary = Traits.create(194,"probe",Vector2.ZERO,Vector2.ZERO,"probe")
	a.hunger = 15.0
	a.thirst = 15.0
	a.food = 0
	a.water = 0
	a.task = "patrol"
	Needs.advance(a,100.0,true)
	check(is_equal_approx(a.hunger,19.5) and is_equal_approx(a.thirst,21.5),"same ordinary needs pace as player")
	a.food = 1
	a.thirst = 80.0
	check(Needs.preferred_resource(a)=="water" and Needs.urgent_supply(a),"missing water prioritized")
	a.food = 0
	a.thirst = 100.0
	a.hp = 100.0
	Needs.advance(a,400.0,true)
	check(a.hp==0.0,"deprivation remains fatal without supplies")
	var world = World.new(194,0,64,World.Profile.TOWN_ID)
	var humans = Humans.new(194,world.profile)
	var sim = Sim.new()
	for i in range(world.profile.bounds.get_area()):
		humans.seed_remote(world,Sim.autonomous_cell(world.profile.bounds,194,i))
	report(world,humans,sim)
	for tick in range(1,8401):
		sim.step(world,humans,1.0)
		if sim.journal.total>last_seq:
			for event in sim.journal.events:
				if event.sequence<=last_seq: continue
				if event.kind=="survivor_death":
					var cause: String = event.details.cause
					deaths[cause] = int(deaths.get(cause,0))+1
			last_seq = sim.journal.total
		if tick%1200==0: report(world,humans,sim)
	print("Balance failures: ",failures)
	quit(0 if failures==0 else 1)
