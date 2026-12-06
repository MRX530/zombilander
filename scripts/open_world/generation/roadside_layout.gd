extends RefCounted
## Stable, non-interactive environmental props. Existing population IDs unchanged.
const Campus=preload("res://scripts/open_world/generation/campus_layout.gd")
const Grid = preload("res://scripts/open_world/core/chunk_coordinates.gd")
const Roads = preload("res://scripts/open_world/generation/road_network.gd")
const Height = preload("res://scripts/open_world/terrain/height_field.gd")
const MAX_PROPS: int = 12
var seed_value: int
var roads: Roads
var heights: Height

func _init(world_seed: int = 1) -> void:
	seed_value = world_seed
	roads = Roads.new(world_seed)
	heights = Height.new(world_seed)

func footprint(kind: String) -> Vector3:
	match kind:
		"pickup": return Vector3(2.0,1.85,4.85)
		"sports": return Vector3(1.9,1.45,4.55)
		"truck": return Vector3(2.4,2.8,6.2)
		"pole": return Vector3(0.36,5.4,0.36)
		"sign": return Vector3(0.25,2.2,0.25)
		"fence": return Vector3(2.4,1.25,0.3)
		"dumpster": return Vector3(1.65,1.2,0.95)
		"barrel": return Vector3(0.65,0.9,0.65)
	return Vector3(0.50,0.35,0.50)

func add_candidate(result: Array[Dictionary],cell: Vector2i,kind: String,p: Vector2,axis: int,buildings: Array,trees: Array) -> void:
	if result.size()>=MAX_PROPS: return
	var dimensions: Vector3 = footprint(kind)
	var size: Vector2 = Vector2(dimensions.x,dimensions.z) if axis==0 else Vector2(dimensions.z,dimensions.x)
	var rect = Rect2(p-size*0.5,size)
	var origin: Vector2 = Vector2(cell)*Grid.CHUNK_SIZE
	var inside = Rect2(origin+Vector2.ONE,Vector2.ONE*(Grid.CHUNK_SIZE-2.0))
	if not inside.encloses(rect): return
	for building in buildings:
		if Campus.path_intersects(building,rect,0.75):return
		var half: Vector2 = building.footprint*0.5+Vector2.ONE*2.4
		if rect.intersects(Rect2(building.position-half,half*2.0)): return
	for tree in trees:
		if rect.grow(0.7).has_point(tree.position): return
	for prior in result:
		var prior_rect: Rect2 = prior.rect
		if rect.grow(0.55).intersects(prior_rect): return
	var low: float = INF
	var high: float = -INF
	for corner in [rect.position,Vector2(rect.end.x,rect.position.y),rect.end,Vector2(rect.position.x,rect.end.y),p]:
		var h: float = heights.height_at(corner.x,corner.y)
		low = minf(low,h)
		high = maxf(high,h)
	if high-low>0.65: return
	result.append({"kind":kind,"position":p,"rect":rect,"size":dimensions,"yaw":0.0 if axis==0 else PI*0.5,"ground":low,"solid":kind!="debris"})

func describe(cell: Vector2i,buildings: Array,trees: Array) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var origin: Vector2 = Vector2(cell)*Grid.CHUNK_SIZE
	var rng = RandomNumberGenerator.new()
	rng.seed = hash([seed_value,cell.x,cell.y,0x620bd])
	for route in roads.describe(cell).routes:
		var axis: int = route.axis
		var corridor: int = floori(float(cell.x if axis==0 else cell.y)/4.0)
		for slot in range(6):
			var along: float = (origin.y if axis==0 else origin.x)+4.5+slot*4.5
			var side: float = 1.0 if rng.randf()>0.5 else -1.0
			var kind: String = ["pole","pickup","sign","dumpster","sports","truck"][slot]
			if slot in [1,4,5] and rng.randf()>0.46: continue
			if slot==3 and rng.randf()>0.7: kind = "barrel"
			var offset: float = 3.9 if kind in ["pickup","sports","truck"] else 5.7
			var cross: float = roads.centerline(axis,corridor,along)+side*offset
			var p = Vector2(cross,along) if axis==0 else Vector2(along,cross)
			var distances: Vector2 = roads.distances_at(p.x,p.y)
			# Keep crossroads clear and the main lane passable.
			if (distances.y if axis==0 else distances.x)<8.5: continue
			add_candidate(result,cell,kind,p,axis,buildings,trees)
	for building in buildings:
		if building.kind=="street_mask":continue
		var front: Vector2 = building.facing
		var side: Vector2 = Vector2(-front.y,front.x)
		var half: float = building.footprint.y*0.5 if absf(side.y)>0.5 else building.footprint.x*0.5
		var p: Vector2 = building.position+side*(half+3.6)
		if not roads.reserved(p.x,p.y,1.5):
			add_candidate(result,cell,"dumpster" if building.kind!="house" else "barrel",p,0,buildings,trees)
		var fence_pos: Vector2 = building.position-side*(half+4.0)
		if not roads.reserved(fence_pos.x,fence_pos.y,1.8):
			add_candidate(result,cell,"fence",fence_pos,0 if absf(front.y)>0.5 else 1,buildings,trees)
	return result
