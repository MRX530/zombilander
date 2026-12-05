extends RefCounted
## Visual-only deterministic decoration. Tree, building and actor IDs are unchanged.
const Campus=preload("res://scripts/open_world/generation/campus_layout.gd")
const Grid = preload("res://scripts/open_world/core/chunk_coordinates.gd")
const Biome = preload("res://scripts/open_world/generation/biome_field.gd")
const Roads = preload("res://scripts/open_world/generation/road_network.gd")
const Height = preload("res://scripts/open_world/terrain/height_field.gd")
const GRASS_SLOTS: int = 576
const SHRUB_SLOTS: int = 36
const FLOWER_SLOTS: int = 48
const GRASS_COLORS: Array[Color] = [Color("#77864a"),Color("#637b43"),Color("#8c9052"),Color("#536c3d"),Color("#a39a63")]
const SHRUB_COLORS: Array[Color] = [Color("#536d43"),Color("#455e39"),Color("#6b7949")]
const FLOWER_COLORS: Array[Color] = [Color("#d0ba79"),Color("#e0d9b3"),Color("#b4a1aa")]
var seed_value: int
var regions: Biome
var roads: Roads
var heights: Height
var patches: FastNoiseLite

func _init(world_seed: int = 1) -> void:
	seed_value = world_seed
	regions = Biome.new(world_seed)
	roads = Roads.new(world_seed)
	heights = Height.new(world_seed)
	patches = Biome.make_field(world_seed ^ 0x20b6a,0.12,2)

func clear_at(p: Vector2,buildings: Array,trees: Array,clearance: float) -> bool:
	if roads.reserved(p.x,p.y,clearance) and (clearance!=0.15 or roads.distance_at(p.x,p.y)<3.55): return false
	for building in buildings:
		if Campus.path_contains(building,p,clearance):return false
		var half: Vector2 = building.footprint*0.5+Vector2.ONE*(1.8+clearance)
		var distance: Vector2 = (p-building.position).abs()
		if distance.x<half.x and distance.y<half.y: return false
	for tree in trees:
		var tree_pos: Vector2 = tree.position
		if p.distance_squared_to(tree_pos)<pow(0.55+clearance,2.0): return false
	return true

func describe(cell: Vector2i,buildings: Array,trees: Array,props: Array = []) -> Dictionary:
	var result: Dictionary = {"grass":[],"shrubs":[],"flowers":[]}
	var origin: Vector2 = Vector2(cell)*Grid.CHUNK_SIZE
	for kind in range(3):
		var count: int = [GRASS_SLOTS,SHRUB_SLOTS,FLOWER_SLOTS][kind]
		var width: int = [24,6,8][kind]
		var rows: int = ceili(float(count)/float(width))
		var size: Vector2 = Vector2(Grid.CHUNK_SIZE/width,Grid.CHUNK_SIZE/rows)
		var clearance: float = [0.15,0.9,0.3][kind]
		var key: String = ["grass","shrubs","flowers"][kind]
		for index in range(count):
			# Permutation spreads the lower-detail prefix evenly over the chunk.
			var slot: int = posmod(index*([73,13,17][kind])+int(posmod(hash([seed_value,cell,kind]),count)),count)
			var rng = RandomNumberGenerator.new()
			rng.seed = hash([seed_value,cell.x,cell.y,kind,slot,0x501fe])
			var p: Vector2 = origin+Vector2((float(slot%width)+rng.randf_range(0.16,0.84))*size.x,(float(floori(float(slot)/width))+rng.randf_range(0.16,0.84))*size.y)
			var weights: Vector3 = regions.weights_at(p.x,p.y)
			var patch: float = smoothstep(-0.45,0.45,patches.get_noise_2d(p.x,p.y))
			# Cluster in drifts, with bare gaps rather than uniformly scattered tufts.
			var chance: float = clampf(weights.dot(Vector3(1.18,1.25,0.55))*(0.10+1.65*patch*patch),0.0,0.93)
			if kind==0 and roads.distance_at(p.x,p.y)<5.4: chance = maxf(chance,0.75*patch+0.28)
			if kind==1: chance = weights.dot(Vector3(0.28,0.66,0.07))*(0.65+patch*0.5)
			elif kind==2: chance = weights.dot(Vector3(0.42,0.22,0.09))*patch
			if rng.randf()>chance or not clear_at(p,buildings,trees,clearance): continue
			var occupied: bool = false
			for prop in props:
				var rect: Rect2 = prop.rect
				if rect.grow(clearance).has_point(p):
					occupied = true
					break
			if occupied: continue
			var palette: Array[Color] = GRASS_COLORS if kind==0 else (SHRUB_COLORS if kind==1 else FLOWER_COLORS)
			var factor: float = rng.randf_range(0.90,1.85) if kind==0 else rng.randf_range(0.70,1.50)
			result[key].append({"position":p,"ground":heights.height_at(p.x,p.y),"scale":factor,"angle":rng.randf_range(0.0,TAU),"color":palette[rng.randi_range(0,palette.size()-1)]})
	return result
