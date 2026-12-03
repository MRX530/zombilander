extends RefCounted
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
	for i in range(count):
		var tick: int = clock.seconds-count+i+1
		world.state.simulation_time = float(tick)
		if world.profile!=null and world.profile.population_revision>=3 and tick%12==1:
			var bounds: Rect2i = world.profile.bounds
			var index: int = tick/12
			var cell := bounds.position+Vector2i(posmod(hash([world.world_seed,index,0x143a]),bounds.size.x),posmod(hash([world.world_seed,index,0x143b]),bounds.size.y))
			humans.seed_remote(world,cell)
		remote.tick(world,humans,tick,journal,budget)
		incidents.tick(world,humans.supplies,tick,journal,camps,occupied)
		expeditions.tick(world,humans.supplies,tick,fposmod(8.0+float(tick)*24.0/1200.0,24.0),journal)

func snapshot() -> Dictionary:
	return {"version":1,"seconds":clock.seconds,"debt":clock.debt,"cursor":remote.cursor,"events":journal.events.duplicate(true),"event_total":journal.total,"expeditions":expeditions.snapshot(),"incidents":incidents.snapshot()}
