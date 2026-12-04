extends SceneTree
const Economy = preload("res://scripts/open_world/survivors/refuge_economy.gd")
const Mission = preload("res://scripts/open_world/survivors/supply_mission.gd")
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
	check(not global_sim.remote.nearby_danger({"position":Vector2.ZERO},{"far":{"position":Vector2(20,20)}}),"distant zombie does not block survivor objectives")
	check(global_sim.remote.nearby_danger({"position":Vector2.ZERO},{"near":{"position":Vector2(4,4)}}),"nearby zombie still blocks unsafe scavenging")
	var finite = WorldModel.new(194,0,12)
	var order: Dictionary = {}
	for i in range(finite.profile.bounds.get_area()):
		var next: Vector2i = GlobalSimulation.autonomous_cell(finite.profile.bounds,194,i)
		check(finite.permits(next) and not order.has(next),"autonomous finite permutation")
		order[next] = true
	for x in range(3):
		finite.load_cell(Vector2i(x,0))
		finite.active[Vector2i(x,0)].zombies.clear()
		finite.unload_cell(Vector2i(x,0))
	var traveler: Dictionary = Traits.create(194,"traveler",Vector2(16,16),Vector2(16,16),"team")
	var stock: Dictionary = {"building:2:0:0":{"food":3,"water":2}}
	Mission.assign(traveler,"building:2:0:0","water",Vector2(80,16))
	check(Mission.valid_record(traveler.supply_mission,stock),"persistent valid objective")
	check(Mission.next_cell(finite,Vector2i.ZERO,Vector2i(2,0))==Vector2i.RIGHT,"multi-cell route")
	check(Mission.reachable_cells(finite,Vector2i.ZERO).size()==3 and Mission.next_cell(finite,Vector2i.ZERO,Vector2i(0,2))==Vector2i.ZERO,"bounded search excludes uninitialized cells")
	var at: Vector2i = Vector2i.ZERO
	for i in range(50):
		at = Mission.advance_remote(finite,traveler,at,traveler.supply_mission,1.0)
	check(at==Vector2i(2,0) and traveler.position.distance_to(Vector2(80,16))<1.0,"actual movement across remote cells")
	var prior: int = traveler.water
	check(Mission.complete(traveler,stock) and stock["building:2:0:0"].water==1 and traveler.water==prior+1 and not traveler.has("supply_mission"),"mission conserves stock and identity")
	check(not Mission.complete(traveler,stock),"no repeated collection")
	var quiet = GlobalSimulation.new()
	quiet.expeditions.tick(finite,Humans.new(194,finite.profile).supplies,100,12.0,quiet.journal)
	check(quiet.expeditions.trips.is_empty(),"new worlds do not spawn anonymous caravans")
	var shared: Dictionary = {"building:2:0:0":{"food":0,"water":2}}
	traveler.home = traveler.position
	traveler["home_site"] = "building:2:0:0"
	traveler.food = 2
	traveler.water = 0
	traveler.thirst = 70.0
	var total_food: int = traveler.food+shared["building:2:0:0"].food
	var total_water: int = traveler.water+shared["building:2:0:0"].water
	var exchange: Dictionary = Economy.exchange_at_home(traveler,traveler.home_site,shared)
	check(exchange.food==1 and exchange.water==-1 and traveler.food==1 and traveler.water==1,"communal deposits and withdrawals")
	check(traveler.food+shared["building:2:0:0"].food==total_food and traveler.water+shared["building:2:0:0"].water==total_water,"shared stock conserved")
	var bridge = Humans.new(194,finite.profile)
	bridge.last_cells = [Vector2i(2,0)]
	bridge.factions.register(traveler)
	finite.load_cell(Vector2i(2,0))
	var people: Dictionary = {"traveler":traveler}
	var before: float = traveler.hp
	check(quiet.remote.transfer(bridge,finite,people,traveler,Vector2i(1,0),Vector2i(2,0),50,quiet.journal),"remote actor transfers into presented region")
	check(people.is_empty() and bridge.active.has("traveler") and bridge.active.traveler.hp==before,"transfer preserves identity and health")
	check(not bridge.receive_migrant(traveler,Vector2i(2,0)),"duplicate transfer rejected")
	bridge.supplies.stores = {"building:2:0:0":{"food":0,"water":0},"building:1:0:0":{"food":4,"water":4}}
	traveler.position = Vector2(48,16)
	check(Economy.consider_relocation(bridge,traveler,"building:1:0:0",Vector2(48,16)) and traveler.home==Vector2(48,16) and traveler.relocated,"depleted refuge can be abandoned for a supplied site")
	bridge.bind_resident(traveler,{"home":Vector2(80,16),"settlement":"former","job":"guard"})
	check(traveler.home==Vector2(48,16) and Economy.valid_home(traveler,bridge.supplies.stores),"reloading assignment cannot undo relocation")
	bridge.last_cells.clear()
	finite.unload_cell(Vector2i(2,0))
	check(bridge.send_migrant("traveler",Vector2i(1,0),51.0) and bridge.active.is_empty() and bridge.dormant[Vector2i(1,0)].has("traveler"),"active actor can return to data-only simulation")
	print("Open world global: %d checks, %d failures" % [checks,failures])
	quit(0 if failures==0 else 1)
