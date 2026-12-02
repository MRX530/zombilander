extends RefCounted
## Composition root: public facade, not a second source of world state.
const Grid = preload("res://scripts/open_world/core/chunk_coordinates.gd")
const Generator = preload("res://scripts/open_world/generation/chunk_generator.gd")
const State = preload("res://scripts/open_world/persistence/chunk_state.gd")
const Streamer = preload("res://scripts/open_world/streaming/chunk_streamer.gd")
const NoiseField = preload("res://scripts/open_world/perception/noise_field.gd")
const Population = preload("res://scripts/open_world/population/zombie_population.gd")
const CHUNK_SIZE: float = Grid.CHUNK_SIZE
const MAX_SOUNDS: int = NoiseField.MAX_SOUNDS
const MAX_RADIUS: int = Streamer.MAX_RADIUS
var state: State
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

func _init(seed_value: int = 1,load_radius: int = 2) -> void:
	state = State.new(seed_value)
	streamer = Streamer.new(load_radius)
	noise = NoiseField.new()
	simulation = Population.new()

static func cell_at(position: Vector2) -> Vector2i:
	return Grid.cell_at(position)

func generate(cell: Vector2i) -> Dictionary:
	return Generator.generate(state.world_seed,cell)

func load_cell(cell: Vector2i) -> void:
	state.load_cell(cell)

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
	return state.snapshot()

func restore(data: Dictionary) -> bool:
	if not state.restore(data): return false
	noise.sounds.clear()
	return true
