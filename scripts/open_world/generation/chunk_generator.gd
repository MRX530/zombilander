extends RefCounted
const Grid = preload("res://scripts/open_world/core/chunk_coordinates.gd")
const BiomeField = preload("res://scripts/open_world/generation/biome_field.gd")
const CHUNK_SIZE: float = Grid.CHUNK_SIZE

static func generate(world_seed: int,cell: Vector2i) -> Dictionary:
	var rng = RandomNumberGenerator.new()
	rng.seed = hash([world_seed,cell.x,cell.y])
	# Consume the legacy draw to preserve existing population IDs and positions.
	rng.randi_range(0,2)
	var center: Vector2 = (Vector2(cell)+Vector2(0.5,0.5))*CHUNK_SIZE
	var region: Dictionary = BiomeField.new(world_seed).describe(center.x,center.y)
	var road: bool = posmod(cell.x,4)==0 or posmod(cell.y,4)==0
	var zombies: Dictionary = {}
	var count: int = rng.randi_range(0,5) if road else rng.randi_range(0,2)
	for i in range(count):
		var id: String = "%d:%d:%d" % [cell.x,cell.y,i]
		var p: Vector2 = Vector2(cell)*CHUNK_SIZE+Vector2(rng.randf_range(2.0,30.0),rng.randf_range(2.0,30.0))
		zombies[id] = {"position":p,"target":p,"memory":0.0}
	return {"cell":cell,"biome":region.biome,"region":region,"road":road,"zombies":zombies}
