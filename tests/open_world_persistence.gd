extends SceneTree
const Incidents = preload("res://scripts/open_world/simulation/building_incidents.gd")
const Weather = preload("res://scripts/open_world/environment/ambient_conditions.gd")
const Expeditions = preload("res://scripts/open_world/simulation/road_expeditions.gd")
const Roads = preload("res://scripts/open_world/generation/road_network.gd")
const WorldModel = preload("res://scripts/open_world/chunk_world.gd")
const Humans = preload("res://scripts/open_world/survivors/survivor_population.gd")
const Traits = preload("res://scripts/open_world/survivors/survivor_traits.gd")
const GlobalSim = preload("res://scripts/open_world/simulation/global_simulation.gd")
const Survival = preload("res://scripts/open_world/survival/player_survival.gd")
const Session = preload("res://scripts/open_world/persistence/session_snapshot.gd")
const Codec = preload("res://scripts/open_world/persistence/save_codec.gd")
const Store = preload("res://scripts/open_world/persistence/save_store.gd")
var checks: int = 0
var failures: int = 0
func check(ok: bool,label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+label)
func _initialize() -> void:
	call_deferred("run")
func finite_world() -> void:
	var world = WorldModel.new(194,2,64)
	var bounds: Rect2i = world.profile.bounds
	var same = WorldModel.new(194,2,64)
	var other = WorldModel.new(195,2,64)
	var found: Dictionary = {}
	var seeded := false
	for x in range(bounds.position.x,bounds.end.x):
		for y in range(bounds.position.y,bounds.end.y):
			var at := (Vector2(x,y)+Vector2(0.5,0.5))*WorldModel.CHUNK_SIZE
			var zone: int = world.profile.zone_index(at)
			found[zone] = int(found.get(zone,0))+1
			if other.profile.zone_index(at)!=zone: seeded = true
	check(bounds.size==Vector2i(64,64) and found.size()==12 and seeded,"all 12 zones cover the seeded 64x64 region")
	var cell: Vector2i = bounds.position
	var off_world := cell-Vector2i.ONE
	var at := (Vector2(cell)+Vector2(0.5,0.5))*WorldModel.CHUNK_SIZE
	world.stream(at,100)
	check(world.active.size()==9 and world.expected_chunks(at)==9,"corner streams nine chunks")
	world.load_cell(off_world)
	check(not world.active.has(off_world) and world.generate(off_world).is_empty(),"outside cells never generate or enter simulation")
	check(world.generate(cell)==same.generate(cell),"profile generation deterministic")
	var zone: int = world.profile.zone_index(at)
	world.discovered[zone] = true
	world.active[cell].zombies.clear()
	var payload: Dictionary = Session.capture(world,Humans.new(194,world.profile),GlobalSim.new(),Survival.new(),at)
	var loaded: Dictionary = Session.stage(Codec.decode(Codec.encode(payload)),2)
	check(not loaded.is_empty() and loaded.world.profile.bounds==bounds and loaded.world.discovered.has(zone),"finite profile and fog survive binary save")
	var previous: Dictionary = payload.duplicate(true)
	previous.world.erase("population_revision")
	var migrated: Dictionary = Session.stage(previous,2)
	check(not migrated.is_empty() and migrated.world.profile.population_revision==2 and migrated.world.changed[cell].is_empty(),"existing finite saves retain cleared cells when unseen population density changes")
	if not loaded.is_empty():
		loaded.world.load_cell(cell)
		check(loaded.world.active[cell].zombies.is_empty(),"cleared cell still empty after restore")
	payload.position = (Vector2(off_world)+Vector2(0.5,0.5))*WorldModel.CHUNK_SIZE
	check(Session.stage(payload).is_empty(),"invalid finite spawn rejected")

func road_expeditions() -> void:
	var world = WorldModel.new(194,2,64)
	world.profile.population_revision = 2
	var humans = Humans.new(194,world.profile)
	var sim = GlobalSim.new()
	var depot: String = "building:0:0:0"
	var receiver: String = "building:4:0:0"
	var scout: String = "building:0:4:0"
	var salvage: String = "building:4:4:0"
	var places := {depot:Vector2(19,16),receiver:Vector2(147,16),scout:Vector2(16,144),salvage:Vector2(147,144)}
	for id in places:
		humans.supplies.active[id] = {"position":places[id],"kind":"warehouse"}
	humans.supplies.stores = {depot:{"water":8},receiver:{"water":1},scout:{"scrap":1,"water":7},salvage:{"scrap":8,"water":7}}
	sim.expeditions.tick(world,humans.supplies,1,23.0,sim.journal)
	check(sim.expeditions.trips.is_empty(),"expeditions wait for daylight")
	sim.expeditions.tick(world,humans.supplies,25,12.0,sim.journal)
	check(sim.expeditions.trips.size()==2 and humans.supplies.stores[depot].water==5,"one supply convoy reserves finite cargo and one salvage party departs")
	if sim.expeditions.trips.size()!=2: return
	var route: PackedVector2Array = sim.expeditions.trips.caravan.route
	var roads := Roads.new(194)
	var on_road := true
	for i in range(1,route.size()-1):
		if roads.distance_at(route[i].x,route[i].y)>0.15: on_road = false
	check(on_road and route[0]==places[depot] and route[-1]==places[receiver],"route uses actual world road centerlines")
	sim.clock.seconds = 37
	for tick in range(26,38): sim.expeditions.tick(world,humans.supplies,tick,12.0,sim.journal)
	var payload: Dictionary = Session.capture(world,humans,sim,Survival.new(),Vector2.ZERO)
	var staged: Dictionary = Session.stage(Codec.decode(Codec.encode(payload)),2)
	check(not staged.is_empty(),"mid-trip world survives a normal session save")
	if staged.is_empty(): return
	var resumed = staged.simulation.expeditions
	check(resumed.snapshot()==sim.expeditions.snapshot() and resumed.sample(Expeditions.TRADE,0)==sim.expeditions.sample(Expeditions.TRADE,0),"cargo and location agree after restore")
	for tick in range(38,230): resumed.tick(staged.world,staged.humans.supplies,tick,23.0,staged.simulation.journal)
	var stock: Dictionary = staged.humans.supplies.stores
	check(resumed.trips.is_empty() and stock[depot].water==5 and stock[receiver].water==4 and stock[scout].scrap==4 and stock[salvage].scrap==5,"both deliveries finish off-screen without creating resources")
	check(staged.simulation.journal.events[-1].kind=="salvage_arrived","returned salvage appears in the journal")

func persistent_fire() -> void:
	var world = WorldModel.new(194,2)
	var humans = Humans.new(194)
	var simulation = GlobalSim.new()
	var cell := Vector2i.ZERO
	var selected := ""
	for x in range(-3,4):
		for y in range(-3,4):
			if not selected.is_empty(): break
			cell = Vector2i(x,y)
			for building in world.generate(cell).buildings:
				if building.kind not in ["shop","warehouse"]: continue
				selected = building.id
				break
	check(not selected.is_empty(),"found a generated commercial site")
	if selected.is_empty(): return
	world.load_cell(cell)
	humans.supplies.sync(world.active,world.active,194)
	for id in humans.supplies.active.keys():
		if id!=selected: humans.supplies.active.erase(id)
	var at: Vector2 = humans.supplies.active[selected].position
	var now := Incidents.FIRST_EVENT
	while Weather.weather_at(194,now)>=2: now += 1
	simulation.clock.seconds = now
	simulation.incidents.tick(world,humans.supplies,now,simulation.journal,{selected:1},"")
	check(simulation.incidents.records.is_empty(),"automatic fires keep player refuges safe")
	simulation.incidents.next_event = now
	simulation.incidents.tick(world,humans.supplies,now,simulation.journal,{},"")
	check(simulation.incidents.burning(selected) and simulation.incidents.heat(at)>0.0 and simulation.incidents.heat(at+Vector2(8,0))==0.0,"active fire imposes local smoke danger")
	var old_food: int = humans.supplies.stores[selected].food
	var burning := Session.capture(world,humans,simulation,Survival.new(),at)
	var restored: Dictionary = Session.stage(Codec.decode(Codec.encode(burning)),2)
	check(not restored.is_empty() and restored.simulation.incidents.burning(selected),"active fire survives a normal save")
	if restored.is_empty(): return
	restored.simulation.clock.seconds += Incidents.DURATION
	restored.simulation.incidents.tick(restored.world,restored.humans.supplies,restored.simulation.clock.seconds,restored.simulation.journal,{},"")
	var food: int = restored.humans.supplies.stores[selected].food
	check(food==floori(float(old_food)*0.5) and restored.simulation.incidents.records[selected].burned,"off-screen fire consumes stock once and leaves a scar")
	var scar := Session.capture(restored.world,restored.humans,restored.simulation,restored.survival,at)
	var reloaded: Dictionary = Session.stage(scar)
	check(not reloaded.is_empty() and reloaded.humans.supplies.stores[selected].food==food and reloaded.simulation.incidents.records[selected].burned,"burned state persists without applying losses again")
	var old: Dictionary = burning.duplicate(true)
	old.simulation.erase("incidents")
	check(not Session.stage(old).is_empty(),"worlds without incident records remain loadable")

func run() -> void:
	persistent_fire()
	road_expeditions()
	finite_world()
	var world = WorldModel.new(194,1)
	var humans = Humans.new(194)
	var sim = GlobalSim.new()
	var survival = Survival.new()
	var cell = Vector2i(-1,2)
	var other = Vector2i(-2,2)
	var position_2d = Vector2(-12,75)
	world.load_cell(cell)
	world.load_cell(other)
	world.active[cell].zombies.clear()
	world.active[other].zombies.clear()
	world.active[other].zombies["z"] = {"position":Vector2(-40,75),"target":Vector2(-40,75),"memory":0.0,"hp":23.0}
	world.unload_cell(other)
	humans.visited[cell] = true
	humans.visited[other] = true
	var actor: Dictionary = Traits.create(194,"npc",position_2d,position_2d,"group")
	humans.factions.register(actor)
	humans.active["npc"] = actor
	humans.supplies.stores["building:-1:2:0"] = {"food":0,"water":1,"wood":0,"scrap":0,"cloth":0}
	var site := "building:-1:2:0"
	humans.supplies.active[site] = {"position":position_2d}
	check(survival.interiors.operate(site,"door_bar",true),"door can be barred from the interior")
	check(not survival.interiors.operate(site,"door_toggle",false),"barred door resists ordinary opening outside")
	check(survival.interiors.loot(site,"pantry",["water"],"water",survival.inventory,humans.supplies)=="water","interior loot transfers existing stock")
	check(survival.interiors.loot(site,"pantry",["water"],"water",survival.inventory,humans.supplies).is_empty(),"searched container cannot duplicate loot")
	survival.inventory.remove("water")
	humans.supplies.stores[site].water = 1
	survival.refuge.camps["building:-1:2:0"] = 2
	survival.inventory.add("scrap",2)
	survival.needs.hp = 65.0
	survival.needs.bleeding = 12.0
	survival.needs.infection = 20.0
	survival.inventory.add("wood",3)
	survival.inventory.add("scrap",1)
	survival.campsystems.build("building:-1:2:0","storage",survival.inventory)
	survival.campsystems.transfer("building:-1:2:0","water",survival.inventory,true)
	survival.transport.owned = true
	survival.transport.parked = position_2d+Vector2(6,0)
	survival.transport.fuel = 42.0
	survival.transport.condition = 83.0
	survival.profession = "medic"
	survival.nature.depleted["herb:-1:2:0"] = 1
	survival.rain_collected["building:-1:2:0"] = 6.0
	sim.clock.seconds = 19
	world.state.simulation_time = 19.0
	sim.journal.record(19,"trade",cell)
	var payload: Dictionary = Session.capture(world,humans,sim,survival,position_2d)
	var interior_restore: Dictionary = Session.stage(payload)
	check(not interior_restore.is_empty() and interior_restore.survival.interiors.door(site)=="barred" and interior_restore.survival.interiors.searched[site].has("pantry"),"door and searched container survive session restore")
	var legacy_payload: Dictionary = payload.duplicate(true)
	legacy_payload.survival.erase("interiors")
	check(not Session.stage(legacy_payload).is_empty(),"legacy saves default to closed doors and unsearched containers")
	var bytes: PackedByteArray = Codec.encode(payload)
	check(Codec.decode(bytes)==payload,"binary exact roundtrip including negative cell keys")
	var broken: PackedByteArray = bytes.duplicate()
	broken[broken.size()-1] = broken[broken.size()-1]^1
	check(Codec.decode(broken).is_empty(),"digest rejects corruption")
	check(Codec.decode(bytes.slice(0,bytes.size()-1)).is_empty(),"reject truncated file")
	var future: PackedByteArray = bytes.duplicate()
	future.encode_u32(4,99)
	check(Codec.decode(future).is_empty(),"reject unsupported version")
	var staged: Dictionary = Session.stage(payload,1)
	check(not staged.is_empty(),"stage valid session")
	if staged.is_empty():
		quit(1)
		return
	var restored_world = staged.world
	check(staged.position==position_2d and restored_world.world_seed==194,"position and seed")
	check(restored_world.changed[cell].is_empty() and restored_world.changed[other]["z"].hp==23.0,"empty populations and zombie health preserved")
	check(staged.humans.dormant[cell].has("npc") and staged.humans.factions.membership.members["npc"]==actor.faction,"survivor and allegiance")
	check(staged.humans.supplies.stores["building:-1:2:0"].food==0,"depleted stock preserved")
	check(staged.survival.inventory.count("scrap")==2 and staged.survival.needs.hp==65.0 and staged.survival.refuge.camps["building:-1:2:0"]==2,"inventory health and refuge")
	check(staged.survival.needs.bleeding==12.0 and staged.survival.needs.infection==20.0 and staged.survival.rain_collected["building:-1:2:0"]==6.0,"persistent health and rain state")
	check(staged.survival.nature.depleted.get("herb:-1:2:0")==1,"depleted natural resources persist")
	check(staged.survival.campsystems.records["building:-1:2:0"].stock.water==1 and staged.survival.transport.fuel==42.0 and staged.survival.transport.owned and staged.survival.profession=="medic","camp and vehicle roundtrip")
	var legacy: Dictionary = payload.duplicate(true)
	for key in ["camp_systems","transport","profession","survival_time","durability","skills"]: legacy.survival.erase(key)
	check(not Session.stage(legacy,1).is_empty(),"legacy save without new modules")
	var broken_camp: Dictionary = payload.duplicate(true)
	broken_camp.survival.camp_systems["building:-1:2:0"].stock.water = -3
	check(Session.stage(broken_camp,1).is_empty(),"invalid camp stock rejected")
	check(staged.simulation.clock.seconds==19 and staged.simulation.journal.total==1,"clock and events")
	restored_world.load_cell(cell)
	staged.humans.sync(restored_world,restored_world.active)
	check(staged.humans.active.has("npc") and not staged.humans.dormant.has(cell),"restored survivor activates once")
	var invalid: Dictionary = payload.duplicate(true)
	invalid.survival.inventory.items["water"] = -1
	check(Session.stage(invalid).is_empty() and survival.needs.hp==65.0,"invalid inventory rejected without mutation")
	invalid = payload.duplicate(true)
	invalid.humans.dormant[cell] = {"npc":actor}
	check(Session.stage(invalid).is_empty(),"duplicate actor rejected")
	var path: String = "user://ow09_test_%d.sav" % Time.get_ticks_usec()
	var store = Store.new(path)
	check(store.write(payload,Session.validate),"first save")
	survival.needs.hp = 70.0
	var second: Dictionary = Session.capture(world,humans,sim,survival,position_2d)
	check(store.write(second,Session.validate),"second save promotes backup")
	var loaded: Dictionary = store.load_valid(Session.validate)
	check(not loaded.is_empty() and loaded.payload.survival.needs.hp==70.0 and not loaded.recovered,"load latest")
	check(not store.write(invalid,Session.validate),"reject bad save")
	var rotation_path: String = path+".rotation"
	var rotating = Store.new(rotation_path)
	check(rotating.write(payload,Session.validate_living) and rotating.write(second,Session.validate_living),"rotate first backup")
	var third: Dictionary = second.duplicate(true)
	third.survival.needs.hp = 80.0
	check(rotating.write(third,Session.validate_living),"third save replaces existing backup")
	check(rotating.read_file(rotation_path+".bak").survival.needs.hp==70.0,"latest valid backup")
	var damaged = FileAccess.open(rotation_path,FileAccess.WRITE)
	damaged.store_string("invalid")
	damaged.close()
	check(rotating.write(third,Session.validate_living),"save after corrupt primary")
	check(rotating.read_file(rotation_path+".bak").survival.needs.hp==70.0,"corrupt primary cannot replace good backup")
	for name in [rotation_path,rotation_path+".tmp",rotation_path+".bak"]:
		if FileAccess.file_exists(name): DirAccess.remove_absolute(ProjectSettings.globalize_path(name))
	var dead_payload: Dictionary = second.duplicate(true)
	dead_payload.survival.needs.hp = 0.0
	check(Session.validate(dead_payload) and not Session.validate_living(dead_payload),"structural validity does not imply living player")
	var dead_path: String = path+".dead_test"
	var dead_store = Store.new(dead_path)
	check(dead_store.write(payload,Session.validate) and dead_store.write(dead_payload,Session.validate),"test dead primary and living backup")
	var living: Dictionary = dead_store.load_valid(Session.validate_living)
	check(not living.is_empty() and living.recovered and living.payload.survival.needs.hp==65.0,"continue uses living backup instead of dead primary")
	for name in [dead_path,dead_path+".tmp",dead_path+".bak"]:
		if FileAccess.file_exists(name): DirAccess.remove_absolute(ProjectSettings.globalize_path(name))
	var file = FileAccess.open(path,FileAccess.WRITE)
	file.store_string("corrupted")
	file.close()
	loaded = store.load_valid(Session.validate)
	check(not loaded.is_empty() and loaded.recovered and loaded.payload.survival.needs.hp==65.0,"recover last valid backup")
	for name in [path,path+".tmp",path+".bak"]:
		if FileAccess.file_exists(name): DirAccess.remove_absolute(ProjectSettings.globalize_path(name))
	check(store.load_valid(Session.validate).is_empty(),"missing save safe")
	var scene = load("res://scenes/open_world_exploration.tscn").instantiate()
	root.add_child(scene)
	scene.set_physics_process(false)
	check(scene.save_store!=null and scene.humans!=null,"scene persistence adapter")
	scene.queue_free()
	await process_frame
	print("Open world persistence: %d checks, %d failures" % [checks,failures])
	quit(0 if failures==0 else 1)
