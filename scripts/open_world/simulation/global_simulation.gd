extends RefCounted
const Grid = preload("res://scripts/open_world/core/chunk_coordinates.gd")
const Incidents = preload("res://scripts/open_world/simulation/building_incidents.gd")
const Expeditions = preload("res://scripts/open_world/simulation/road_expeditions.gd")
const Clock = preload("res://scripts/open_world/simulation/world_clock.gd")
const Remote = preload("res://scripts/open_world/simulation/remote_regions.gd")
const Journal = preload("res://scripts/open_world/simulation/event_journal.gd")
const WorldModel = preload("res://scripts/open_world/chunk_world.gd")
const Humans = preload("res://scripts/open_world/survivors/survivor_population.gd")
var expeditions := Expeditions.new()
var incidents := Incidents.new()
var clock = Clock.new()
var remote = Remote.new()
var journal = Journal.new()
var budget: int = 4
const SeedPreparation = preload("res://scripts/open_world/simulation/remote_seed_preparation.gd")
var seed_preparation = SeedPreparation.new()
var threaded_seeding: bool = false
var seed_cursor: int = -1
var seed_commits: int = 0
var seed_commit_peak_usec: int = 0

static func due_seeds(seconds: int) -> int:
	return int(float(seconds+2)/3.0)

func service_seed(world: WorldModel,humans: Humans) -> void:
	# Poll is nonblocking; the simulation clock never waits for a worker.
	seed_preparation.poll()
	var due: int = due_seeds(clock.seconds)
	var cell: Vector2i = autonomous_cell(world.profile.bounds,world.world_seed,seed_cursor)
	if seed_cursor<due:
		var prepared: Dictionary = seed_preparation.take(seed_cursor)
		if not prepared.is_empty():
			var started: int = Time.get_ticks_usec()
			humans.seed_remote(world,cell,prepared)
			seed_commit_peak_usec = maxi(seed_commit_peak_usec,Time.get_ticks_usec()-started)
			seed_commits += 1
			seed_cursor += 1
			cell = autonomous_cell(world.profile.bounds,world.world_seed,seed_cursor)
		elif seed_preparation.worker==null and world.state.known.has(cell):
			seed_cursor += 1
			cell = autonomous_cell(world.profile.bounds,world.world_seed,seed_cursor)
	# Prepare one sector ahead, even between the three-second logical deadlines.
	seed_preparation.request(world.world_seed,cell,world.profile,seed_cursor)

func stop_preparation() -> void:
	seed_preparation.stop()

func step(world: WorldModel,humans: Humans,delta: float,camps: Dictionary = {},occupied: String = "") -> void:
	if seed_cursor<0: seed_cursor = due_seeds(clock.seconds)
	var count: int = clock.advance(delta)
	var proportional: bool = world.profile!=null and world.profile.population_revision>=3
	for i in range(count):
		var tick: int = clock.seconds-count+i+1
		world.state.simulation_time = float(tick)
		if proportional and not threaded_seeding and seed_cursor<due_seeds(tick):
			var bounds: Rect2i = world.profile.bounds
			var index: int = seed_cursor
			var cell: Vector2i = autonomous_cell(bounds,world.world_seed,index)
			humans.seed_remote(world,cell)
			seed_cursor = index+1
		if not proportional: remote.tick(world,humans,tick,journal,budget)
		incidents.tick(world,humans.supplies,tick,journal,camps,occupied)
		expeditions.tick(world,humans.supplies,tick,fposmod(8.0+float(tick)*24.0/1200.0,24.0),journal)
	if proportional:
		if threaded_seeding: service_seed(world,humans)
		remote.schedule(world,humans,clock.seconds,delta,journal)

## Serpentine permutation covers the entire finite map once per cycle.
## Adjacent sectors initialize together rather than isolated random islands.
static func autonomous_cell(bounds: Rect2i,seed_value: int,index: int) -> Vector2i:
	var count: int = bounds.get_area()
	var offset: int = posmod(hash([seed_value,0x15ab]),count)
	var slot: int = posmod(index+offset,count)
	var row: int = int(float(slot)/float(bounds.size.x))
	var column: int = slot%bounds.size.x
	if row%2==1: column = bounds.size.x-1-column
	return bounds.position+Vector2i(column,row)

func snapshot() -> Dictionary:
	return {"version":1,"seconds":clock.seconds,"debt":clock.debt,"cursor":remote.cursor,"seed_cursor":seed_cursor if seed_cursor>=0 else due_seeds(clock.seconds),"events":journal.events.duplicate(true),"event_total":journal.total,"expeditions":expeditions.snapshot(),"incidents":incidents.snapshot()}
