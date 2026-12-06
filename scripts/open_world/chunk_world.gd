extends RefCounted
## Composition root: public facade, not a second source of world state.
const Profile = preload("res://scripts/open_world/generation/finite_world.gd")
const Grid = preload("res://scripts/open_world/core/chunk_coordinates.gd")
const Generator = preload("res://scripts/open_world/generation/chunk_generator.gd")
const Layout = preload("res://scripts/open_world/generation/settlement_layout.gd")
const State = preload("res://scripts/open_world/persistence/chunk_state.gd")
const Streamer = preload("res://scripts/open_world/streaming/chunk_streamer.gd")
const NoiseField = preload("res://scripts/open_world/perception/noise_field.gd")
const Population = preload("res://scripts/open_world/population/zombie_population.gd")
const CHUNK_SIZE: float = Grid.CHUNK_SIZE
const MAX_SOUNDS: int = NoiseField.MAX_SOUNDS
const MAX_RADIUS: int = Streamer.MAX_RADIUS
var state: State
var profile: Profile:
	get: return state.profile
var discovered: Dictionary = {}
var streamer: Streamer
var noise: NoiseField
var simulation: Population

# Compatibility accessors for the first integration tests and adapters.
var world_seed: int:
	get: return state.world_seed
var radius: int:
	get: return streamer.radius
var active: Dictionary:
	get: return state.active
var changed: Dictionary:
	get: return state.changed
var dirty: Dictionary:
	get: return state.dirty
var sounds: Array[Dictionary]:
	get: return noise.sounds

func _init(seed_value: int = 1,load_radius: int = 2,finite_size: int = 0,layout_id: String = Profile.ID) -> void:
	state = State.new(seed_value)
	if finite_size>0:
		state.profile = Profile.new(seed_value,finite_size)
		state.profile.layout_id = layout_id
	streamer = Streamer.new(load_radius)
	noise = NoiseField.new()
	simulation = Population.new()

static func cell_at(position: Vector2) -> Vector2i:
	return Grid.cell_at(position)

func generate(cell: Vector2i) -> Dictionary:
	return Generator.generate(state.world_seed,cell,profile)

func permits(cell: Vector2i) -> bool:
	return profile==null or profile.contains(cell)

func expected_chunks(at: Vector2) -> int:
	if profile==null: return (2*radius+1)*(2*radius+1)
	var window := Rect2i(Grid.cell_at(at)-Vector2i.ONE*radius,Vector2i.ONE*(2*radius+1))
	return profile.bounds.intersection(window).get_area()

func load_cell(cell: Vector2i,include_parcels: bool = true,shared_layout: Layout = null) -> void:
	state.load_cell(cell,include_parcels,shared_layout)

func unload_cell(cell: Vector2i) -> void:
	state.unload_cell(cell)

func stream(position: Vector2,load_budget: int = 2) -> void:
	streamer.stream(state,position,load_budget)

static func hearing_radius(people: int,fighting: bool,shots: int = 0) -> float:
	return NoiseField.hearing_radius(people,fighting,shots)

func report_activity(position: Vector2,people: int,fighting: bool,shots: int = 0) -> float:
	return noise.report_activity(position,people,fighting,shots)

func population() -> int:
	return state.population()

func kill(cell: Vector2i,id: String) -> bool:
	return state.kill(cell,id)

func step(delta: float,context: Dictionary = {}) -> void:
	simulation.step(state,noise,delta,context)

func snapshot() -> Dictionary:
	var data := state.snapshot()
	if profile!=null:
		data["profile"] = profile.layout_id
		data["size"] = profile.bounds.size.x
		data["population_revision"] = profile.population_revision
		data["discovered"] = discovered.keys()
	return data

func restore(data: Dictionary) -> bool:
	var id = data.get("profile","legacy")
	var candidate: Profile
	var visited: Dictionary = {}
	if id in [Profile.ID,Profile.TOWN_ID]:
		var size = data.get("size")
		if not size is int or size<Profile.MIN_SIZE or size>Profile.MAX_SIZE or not data.get("seed") is int: return false
		candidate = Profile.new(data.seed,size)
		candidate.layout_id = id
		var revision = data.get("population_revision",2)
		if not revision is int or revision<1 or revision>Profile.POPULATION_REVISION: return false
		candidate.population_revision = revision
		if not data.get("populations") is Dictionary: return false
		for cell in data.populations:
			if not cell is Vector2i or not candidate.contains(cell): return false
		var zones = data.get("discovered",[])
		if not zones is Array or zones.size()>candidate.zones.size(): return false
		for zone in zones:
			if not zone is int or zone<0 or zone>=candidate.zones.size() or visited.has(zone): return false
			visited[zone] = true
	elif id!="legacy": return false
	if not state.restore(data): return false
	state.profile = candidate
	discovered = visited
	noise.sounds.clear()
	return true
