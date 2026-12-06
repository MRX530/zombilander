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

func step(world: WorldModel,humans: Humans,delta: float,camps: Dictionary = {},occupied: String = "") -> void:
	var count: int = clock.advance(delta)
	var proportional: bool = world.profile!=null and world.profile.population_revision>=3
	for i in range(count):
		var tick: int = clock.seconds-count+i+1
		world.state.simulation_time = float(tick)
		if proportional and tick%3==1:
			var bounds: Rect2i = world.profile.bounds
			var index: int = int(float(tick)/3.0)
			var cell: Vector2i = autonomous_cell(bounds,world.world_seed,index)
			humans.seed_remote(world,cell)
		if not proportional: remote.tick(world,humans,tick,journal,budget)
		incidents.tick(world,humans.supplies,tick,journal,camps,occupied)
		expeditions.tick(world,humans.supplies,tick,fposmod(8.0+float(tick)*24.0/1200.0,24.0),journal)
	if proportional: remote.schedule(world,humans,clock.seconds,delta,journal)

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
	return {"version":1,"seconds":clock.seconds,"debt":clock.debt,"cursor":remote.cursor,"events":journal.events.duplicate(true),"event_total":journal.total,"expeditions":expeditions.snapshot(),"incidents":incidents.snapshot()}
