extends RefCounted
const Profile = preload("res://scripts/open_world/generation/finite_world.gd")
const Generator = preload("res://scripts/open_world/generation/chunk_generator.gd")
const Builder = preload("res://scripts/open_world/terrain/chunk_mesh.gd")
const Height = preload("res://scripts/open_world/terrain/height_field.gd")
const Biome = preload("res://scripts/open_world/generation/biome_field.gd")
const Roads = preload("res://scripts/open_world/generation/road_network.gd")
const Vegetation = preload("res://scripts/open_world/generation/vegetation_layout.gd")
const Roadside = preload("res://scripts/open_world/generation/roadside_layout.gd")
const Cover = preload("res://scripts/open_world/generation/ground_cover_layout.gd")
const Town = preload("res://scripts/open_world/terrain/town_dressing.gd")
const District=preload("res://scripts/open_world/generation/district_blocks.gd")
const LIMIT: int = 4
var ready: Dictionary = {}
var worker: Thread
var running_cell: Vector2i
var hits: int = 0
var completed: int = 0
var enabled: bool = false

static func prepare(seed_value: int,cell: Vector2i,profile: Profile = null) -> Dictionary:
	var data: Dictionary = Generator.generate(seed_value,cell,profile)
	var mesh := Builder.build(Height.new(seed_value),cell,Biome.new(seed_value),Roads.new(seed_value),profile,data.buildings)
	var trees: Array[Dictionary] = []
	var props: Array[Dictionary] = []
	if data.town: return {"mesh":mesh,"trees":trees,"props":props,"cover":Town.cover_layout(cell,data,Height.new(seed_value),Roads.new(seed_value),seed_value)}
	var buildings: Array = District.environment(data.buildings,data.get("secondary_streets",[]))
	trees = Vegetation.new(seed_value).describe(cell,buildings)
	props = Roadside.new(seed_value).describe(cell,buildings,trees)
	return {"mesh":mesh,"trees":trees,"props":props,"cover":Cover.new(seed_value).describe(cell,buildings,trees,props)}

func poll() -> void:
	if worker==null or worker.is_alive(): return
	var data: Dictionary = worker.wait_to_finish()
	worker = null
	if not data.is_empty():
		if ready.size()>=LIMIT: ready.erase(ready.keys()[0])
		ready[running_cell] = data
		completed += 1

func request(seed_value: int,cell: Vector2i,profile: Profile = null) -> void:
	if not enabled: return
	poll()
	if worker!=null or ready.has(cell): return
	running_cell = cell
	worker = Thread.new()
	if worker.start(prepare.bind(seed_value,cell,profile),Thread.PRIORITY_LOW)!=OK: worker = null

func take(cell: Vector2i) -> Dictionary:
	poll()
	if not ready.has(cell): return {}
	var data: Dictionary = ready[cell]
	ready.erase(cell)
	hits += 1
	return data

func stop() -> void:
	if worker!=null:
		worker.wait_to_finish()
		worker = null
	ready.clear()
