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

func run() -> void:
	var world = World.new(194,0,64,Profile.TOWN_ID)
	var humans = Humans.new(194,world.profile)
	var sim = Sim.new()
	sim.threaded_seeding = true
	var baseline_world = World.new(194,0,64,Profile.TOWN_ID)
	var baseline_humans = Humans.new(194,baseline_world.profile)
	var max_service: int = 0
	var deadline: int = Time.get_ticks_msec()+30000
	var initial_known: int = world.state.known_cells.size()
	sim.step(world,humans,1.0)
	# Persist outstanding logical work rather than silently skipping sectors.
	var staged: Dictionary = Snapshot.stage(Snapshot.capture(world,humans,sim,Survival.new(),Vector2(16,16)),0)
	check(not staged.is_empty(),"pending seed snapshot stages")
	if not staged.is_empty(): check(staged.simulation.seed_cursor==sim.seed_cursor,"pending seed cursor roundtrip")
	check(world.state.known_cells.size()==initial_known,"first step did not synchronously generate a cell")
	# Compare the same logical instant in both implementations. Evolution
	# is tested separately: migrating infected are not generation failures.
	while sim.seed_cursor<12 and Time.get_ticks_msec()<deadline:
		if sim.seed_cursor>=Sim.due_seeds(sim.clock.seconds):
			sim.clock.advance(1.0)
			world.state.simulation_time = float(sim.clock.seconds)
		var previous: int = sim.seed_cursor
		var started: int = Time.get_ticks_usec()
		sim.service_seed(world,humans)
		max_service = maxi(max_service,Time.get_ticks_usec()-started)
		if sim.seed_cursor>previous:
			var cell: Vector2i = Sim.autonomous_cell(world.profile.bounds,194,previous)
			baseline_world.state.simulation_time = world.state.simulation_time
			check(baseline_humans.seed_remote(baseline_world,cell),"synchronous reference seeded")
			check(world.changed==baseline_world.changed,"identical infected state at commit "+str(cell))
			check(humans.dormant==baseline_humans.dormant,"identical resident state at commit "+str(cell))
			check(humans.supplies.stores==baseline_humans.supplies.stores,"identical stocks at commit "+str(cell))
		OS.delay_msec(2)
	sim.stop_preparation()
	check(sim.seed_cursor==12 and sim.seed_commits==12,"all twelve scheduled sectors committed")
	check(world.state.known_cells.size()==12 and world.active.is_empty(),"remote sectors not presented")
	check(world.state.known_cells==baseline_world.state.known_cells,"sector order preserved")
	# Run equivalent remote evolution on both fully initialized worlds,
	# including migration, combat and supply missions.
	var reference = Sim.new()
	for offset in range(1,17):
		var now: int = sim.clock.seconds+offset
		world.state.simulation_time = float(now)
		baseline_world.state.simulation_time = float(now)
		sim.remote.schedule(world,humans,now,1.0,sim.journal)
		reference.remote.schedule(baseline_world,baseline_humans,now,1.0,reference.journal)
		check(world.changed==baseline_world.changed,"infected evolution equivalent at "+str(now))
		check(humans.dormant==baseline_humans.dormant,"resident evolution equivalent at "+str(now))
		check(humans.supplies.stores==baseline_humans.supplies.stores,"stock evolution equivalent at "+str(now))
	check(sim.journal.events==reference.journal.events,"remote events identical")
	# No artificial wall-clock gate determines simulation identity or logical cadence.
	print("REMOTE_THREAD ",JSON.stringify({"commits":sim.seed_commits,"commit_peak_ms":float(sim.seed_commit_peak_usec)/1000.0,"service_peak_ms":float(max_service)/1000.0,"failures":failures}))
	quit(0 if failures==0 else 1)
