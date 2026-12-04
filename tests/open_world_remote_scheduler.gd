extends SceneTree
const World = preload("res://scripts/open_world/chunk_world.gd")
const Humans = preload("res://scripts/open_world/survivors/survivor_population.gd")
const Sim = preload("res://scripts/open_world/simulation/global_simulation.gd")
const Profile = preload("res://scripts/open_world/generation/finite_world.gd")
const Snapshot = preload("res://scripts/open_world/persistence/session_snapshot.gd")
const Survival = preload("res://scripts/open_world/survival/player_survival.gd")
var failures: int = 0
func _initialize() -> void:
	call_deferred("run")
func check(ok: bool,message: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: "+message)
func inspect(world: World,humans: Humans,sim: Sim) -> Dictionary:
	var oldest: float = 0.0
	var actor_oldest: float = 0.0
	var lagged: int = 0
	var living: int = 0
	var infected: int = 0
	var inhabited: int = 0
	var ids: Dictionary = {}
	for cell in world.changed:
		var people: Dictionary = humans.dormant.get(cell,{})
		var zombies: Dictionary = world.changed[cell]
		if people.is_empty() and zombies.is_empty(): continue
		inhabited += 1
		var lag: float = sim.clock.seconds-float(world.state.remote_since.get(cell,sim.clock.seconds))
		oldest = maxf(oldest,lag)
		if lag>12.0: lagged += 1
		living += people.size()
		infected += zombies.size()
		for group in [people,zombies]:
			for id in group:
				check(not ids.has(id),"duplicate remote ID "+str(id))
				ids[id] = true
				actor_oldest = maxf(actor_oldest,sim.clock.seconds-float(group[id].get("remote_at",sim.clock.seconds)))
	return {"tick":sim.clock.seconds,"known":world.state.known_cells.size(),"inhabited":inhabited,"humans":living,"zombies":infected,"lagged":lagged,"oldest":oldest,"actor_oldest":actor_oldest}
func save_ok(world: World,humans: Humans,sim: Sim) -> bool:
	return not Snapshot.stage(Snapshot.capture(world,humans,sim,Survival.new(),Vector2(16,16)),0).is_empty()
func run() -> void:
	var world = World.new(194,0,64,Profile.TOWN_ID)
	var humans = Humans.new(194,world.profile)
	var sim = Sim.new()
	for tick in range(1,3601):
		sim.step(world,humans,1.0)
		if tick in [300,1200,2400,3600]:
			var result: Dictionary = inspect(world,humans,sim)
			print("REMOTE_3DAY ",JSON.stringify(result))
			check(result.lagged==0 and result.actor_oldest<=12.0,"bounded remote sector/actor lag at "+str(tick))
			check(save_ok(world,humans,sim),"save roundtrip at "+str(tick))
	check(world.state.known_cells.size()==1200,"unchanged autonomous seeding cadence")
	# Preseed a separate full-size world. Test scheduling at real physics cadence.
	world = World.new(194,0,64,Profile.TOWN_ID)
	humans = Humans.new(194,world.profile)
	sim = Sim.new()
	for i in range(world.profile.bounds.get_area()):
		humans.seed_remote(world,Sim.autonomous_cell(world.profile.bounds,194,i))
	var samples: Array[int] = []
	var max_scans: int = 0
	var total: int = 0
	for i in range(1800):
		var started: int = Time.get_ticks_usec()
		sim.step(world,humans,1.0/60.0)
		var elapsed: int = Time.get_ticks_usec()-started
		total += elapsed
		samples.append(elapsed)
		max_scans = maxi(max_scans,sim.remote.last_scanned)
	samples.sort()
	var full: Dictionary = inspect(world,humans,sim)
	full.merge({"avg_ms":float(total)/1800.0/1000.0,"p95_ms":samples[1709]/1000.0,"max_ms":samples[-1]/1000.0,"max_scans":max_scans})
	print("REMOTE_FULL ",JSON.stringify(full))
	check(full.known==4096 and full.lagged==0 and full.actor_oldest<=12.0,"full map stays current")
	check(max_scans<=9,"work split across physics frames")
	check(save_ok(world,humans,sim),"full-map save roundtrip")
	# Recreate an old overdue save without silently advancing actors twice.
	world = World.new(194,0,12,Profile.TOWN_ID)
	humans = Humans.new(194,world.profile)
	sim = Sim.new()
	var cell := Vector2i.ZERO
	world.load_cell(cell)
	world.active[cell].zombies.clear()
	world.active[cell].zombies["probe"] = {"position":Vector2(16,16),"target":Vector2(16,16),"memory":0.0,"hp":60.0}
	world.unload_cell(cell)
	sim.clock.seconds = 100
	for i in range(4): sim.remote.schedule(world,humans,100,1.0,sim.journal)
	check(world.state.remote_since[cell]==12.0 and world.changed[cell].probe.remote_at==12.0,"at most one bounded catch-up per tick")
	for tick in range(101,111): sim.remote.schedule(world,humans,tick,1.0,sim.journal)
	check(world.state.remote_since[cell]==110.0 and world.changed[cell].probe.remote_at==110.0,"old backlog recovered without skipping time")
	print("Remote scheduler: ",failures," failures")
	quit(0 if failures==0 else 1)
