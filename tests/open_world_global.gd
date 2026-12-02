extends SceneTree
const WorldModel = preload("res://scripts/open_world/chunk_world.gd")
const Humans = preload("res://scripts/open_world/survivors/survivor_population.gd")
const Traits = preload("res://scripts/open_world/survivors/survivor_traits.gd")
const GlobalSimulation = preload("res://scripts/open_world/simulation/global_simulation.gd")
const Clock = preload("res://scripts/open_world/simulation/world_clock.gd")
const Journal = preload("res://scripts/open_world/simulation/event_journal.gd")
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
	var clock = Clock.new()
	check(clock.advance(0.5)==0 and clock.advance(0.5)==1,"fixed clock")
	check(clock.advance(10.0)==4 and clock.debt==6.0,"bounded clock backlog")
	check(clock.advance(0.01)==4 and clock.seconds==9,"debt retained")
	var journal = Journal.new()
	for i in range(80): journal.record(i,"test",Vector2i.ZERO)
	check(journal.events.size()==64 and journal.total==80,"bounded event journal")
	var world = WorldModel.new(194,0)
	var humans = Humans.new(194)
	var global_sim = GlobalSimulation.new()
	var cell = Vector2i.ZERO
	var neighbor = Vector2i(1,0)
	world.load_cell(cell)
	world.active[cell].zombies.clear()
	world.active[cell].zombies["z"] = {"position":Vector2(3,3),"target":Vector2(3,3),"memory":0.0,"hp":60.0}
	world.unload_cell(cell)
	world.load_cell(neighbor)
	world.active[neighbor].zombies.clear()
	world.unload_cell(neighbor)
	humans.visited[cell] = true
	humans.visited[neighbor] = true
	var a: Dictionary = Traits.create(194,"a",Vector2(4,3),Vector2(4,3),"a")
	a.hp = 100.0
	a.courage = 0.8
	a.hunger = 20.0
	a.thirst = 20.0
	a.food = 1
	a.water = 1
	humans.factions.register(a)
	humans.dormant[cell] = {"a":a}
	global_sim.step(world,humans,1.0)
	check(a.hp<100.0 and a.hunger>20.0,"remote needs and zombie encounter")
	check(world.active.is_empty() and world.changed[cell]["z"].hp<60.0,"remote fight without physical nodes")
	check(global_sim.journal.total>0,"causal event recorded")
	world.load_cell(cell)
	var hp: float = world.active[cell].zombies["z"].hp
	global_sim.step(world,humans,1.0)
	check(world.active[cell].zombies["z"].hp==hp,"remote does not double simulate active cell")
	world.unload_cell(cell)
	# Clear threats; force scarcity-driven migration to known neighboring stock.
	world.changed[cell].clear()
	a.water = 0
	a.thirst = 90.0
	a.food = 1
	a.hp = 100.0
	humans.supplies.stores["building:1:0:0"] = {"food":0,"water":3}
	global_sim.step(world,humans,1.0)
	check(humans.dormant.has(neighbor) and humans.dormant[neighbor].has("a") and not humans.dormant.has(cell),"human migration conserves ID")
	check(humans.supplies.stores["building:1:0:0"].water==3,"migration does not create or take supplies twice")
	global_sim.step(world,humans,1.0)
	check(a.water==1 and humans.supplies.stores["building:1:0:0"].water==2,"remote scavenging consumes stock")
	world.load_cell(neighbor)
	humans.sync(world,world.active)
	check(humans.active.has("a") and not humans.dormant.has(neighbor),"remote migrant loads once")
	world.unload_cell(neighbor)
	humans.sync(world,{})
	# Isolated remote population with one zombie; migrations cannot create copies.
	world.changed[cell]["m"] = {"position":Vector2(4,4),"target":Vector2(4,4),"memory":0.0,"hp":60.0}
	humans.dormant.clear()
	var moved: bool = false
	for i in range(120):
		global_sim.step(world,humans,1.0)
		if world.changed[neighbor].has("m"): moved = true
		check(world.changed[cell].size()+world.changed[neighbor].size()==1,"conserve remote population")
	check(moved,"remote zombie crosses known boundary")
	check(world.state.known_cells.size()==2,"remote never generates unknown cells")
	for i in range(40):
		var extra = Vector2i(100+i,0)
		world.load_cell(extra)
		world.unload_cell(extra)
	global_sim.budget = 2
	global_sim.step(world,humans,1.0)
	check(global_sim.remote.last_processed<=2 and global_sim.remote.last_scanned<=8,"bounded scheduling")
	check(global_sim.snapshot().seconds==global_sim.clock.seconds,"global snapshot")
	print("Open world global: %d checks, %d failures" % [checks,failures])
	quit(0 if failures==0 else 1)
