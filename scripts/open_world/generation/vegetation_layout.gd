extends RefCounted
const Campus=preload("res://scripts/open_world/generation/campus_layout.gd")
const Grid = preload("res://scripts/open_world/core/chunk_coordinates.gd")
const BiomeField = preload("res://scripts/open_world/generation/biome_field.gd")
const RoadNetwork = preload("res://scripts/open_world/generation/road_network.gd")
const HeightField = preload("res://scripts/open_world/terrain/height_field.gd")
const MAX_TREES: int = 16
var seed_value: int
var regions: BiomeField
var roads: RoadNetwork
var heights: HeightField

func _init(world_seed: int = 1) -> void:
	seed_value = world_seed
	regions = BiomeField.new(world_seed)
	roads = RoadNetwork.new(world_seed)
	heights = HeightField.new(world_seed)

func describe(cell: Vector2i,buildings: Array) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var origin: Vector2 = Vector2(cell)*Grid.CHUNK_SIZE
	for i in range(MAX_TREES):
		var rng = RandomNumberGenerator.new()
		rng.seed = hash([seed_value,cell.x,cell.y,i,0x7b13])
		var p: Vector2 = origin+Vector2(4.0+float(i%4)*8.0,4.0+float(floori(float(i)/4.0))*8.0)
		p += Vector2(rng.randf_range(-1.5,1.5),rng.randf_range(-1.5,1.5))
		var density: float = regions.describe(p.x,p.y).vegetation_density
		if rng.randf()>density or roads.reserved(p.x,p.y,1.6): continue
		var clear: bool = true
		for building in buildings:
			if Campus.path_contains(building,p,1.2):
				clear=false
				break
			var delta: Vector2 = (p-building.position).abs()
			var half: Vector2 = building.footprint*0.5+Vector2.ONE*2.0
			if delta.x<half.x and delta.y<half.y:
				clear = false
				break
		if not clear: continue
		result.append({"id":"tree:%d:%d:%d" % [cell.x,cell.y,i],"position":p,"height":rng.randf_range(3.1,5.3),"ground":heights.height_at(p.x,p.y),"variant":rng.randi_range(0,2)})
	return result
