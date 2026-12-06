extends RefCounted
## Owns loaded data and sparse population overrides. No scene dependencies.
const Generator = preload("res://scripts/open_world/generation/chunk_generator.gd")
const Layout = preload("res://scripts/open_world/generation/settlement_layout.gd")
const Profile = preload("res://scripts/open_world/generation/finite_world.gd")
var profile: Profile
const Grid = preload("res://scripts/open_world/core/chunk_coordinates.gd")
var world_seed: int
var active: Dictionary = {}
var changed: Dictionary = {}
var dirty: Dictionary = {}
var known_cells: Array[Vector2i] = []
var known: Dictionary = {}
var remote_since: Dictionary = {}
var simulation_time: float = 0.0

func _init(seed_value: int = 1) -> void:
	world_seed = seed_value

func load_cell(cell: Vector2i,include_parcels: bool = true,shared_layout: Layout = null) -> void:
	if active.has(cell) or (profile!=null and not profile.contains(cell)): return
	install_generated(cell,Generator.generate(world_seed,cell,profile,include_parcels,shared_layout))

## The worker supplies fresh deterministic data; only the main thread mutates state.
func install_generated(cell: Vector2i,data: Dictionary) -> void:
	if active.has(cell) or data.is_empty() or (profile!=null and not profile.contains(cell)): return
	if not known.has(cell):
		known[cell] = true
		known_cells.append(cell)
	remote_since.erase(cell)
	if changed.has(cell):
		data.zombies = changed[cell].duplicate(true)
	active[cell] = data

func unload_cell(cell: Vector2i) -> void:
	if not active.has(cell): return
	# Retain the existing population, including empty cells, for remote simulation.
	changed[cell] = active[cell].zombies.duplicate(true)
	for actor in changed[cell].values(): actor["remote_at"] = simulation_time
	remote_since[cell] = simulation_time
	dirty.erase(cell)
	active.erase(cell)

func population() -> int:
	var count: int = 0
	for data in active.values(): count += data.zombies.size()
	return count

func kill(cell: Vector2i,id: String) -> bool:
	if not active.has(cell) or not active[cell].zombies.has(id): return false
	active[cell].zombies.erase(id)
	dirty[cell] = true
	return true

func snapshot() -> Dictionary:
	var populations: Dictionary = changed.duplicate(true)
	for cell in active:
		populations[cell] = active[cell].zombies.duplicate(true)
	return {"version":1,"seed":world_seed,"populations":populations}

func restore(data: Dictionary) -> bool:
	if data.get("version")!=1 or not data.get("seed") is int or not data.get("populations") is Dictionary: return false
	for cell in data.populations:
		if not cell is Vector2i or not data.populations[cell] is Dictionary: return false
		for id in data.populations[cell]:
			var z = data.populations[cell][id]
			if not id is String or not z is Dictionary: return false
			if not z.get("position") is Vector2 or not z.get("target") is Vector2: return false
			if not z.position.is_finite() or not z.target.is_finite() or Grid.cell_at(z.position)!=cell: return false
			if not (z.get("memory") is float or z.get("memory") is int): return false
			if not is_finite(float(z.memory)) or float(z.memory)<0.0: return false
			if not (z.get("hp",60.0) is float or z.get("hp",60.0) is int): return false
			if not is_finite(float(z.get("hp",60.0))) or float(z.get("hp",60.0))<=0.0 or float(z.get("hp",60.0))>60.0: return false
	world_seed = data.seed
	changed = data.populations.duplicate(true)
	active.clear()
	dirty.clear()
	known.clear()
	known_cells.clear()
	remote_since.clear()
	for cell in changed:
		known[cell] = true
		known_cells.append(cell)
		remote_since[cell] = simulation_time
	return true
