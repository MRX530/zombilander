extends Node3D
## Converts the existing logical active window into scene nodes.
## The world state is authoritative; this adapter never generates enemies.
const WorldModel = preload("res://scripts/open_world/chunk_world.gd")
const HeightField = preload("res://scripts/open_world/terrain/height_field.gd")
const BiomeField = preload("res://scripts/open_world/generation/biome_field.gd")
const RoadNetwork = preload("res://scripts/open_world/generation/road_network.gd")
const Builder = preload("res://scripts/open_world/terrain/chunk_mesh.gd")
const TerrainChunk = preload("res://scripts/open_world/terrain/terrain_chunk.gd")
const BuildingVisual = preload("res://scripts/open_world/terrain/building_visual.gd")
const Vegetation = preload("res://scripts/open_world/generation/vegetation_layout.gd")
const CoverLayout = preload("res://scripts/open_world/generation/ground_cover_layout.gd")
const CoverVisual = preload("res://scripts/open_world/terrain/ground_cover_visual.gd")
const RoadsideLayout = preload("res://scripts/open_world/generation/roadside_layout.gd")
const RoadsideVisual = preload("res://scripts/open_world/terrain/roadside_visual.gd")
const Grid = preload("res://scripts/open_world/core/chunk_coordinates.gd")
var world: WorldModel
var field: HeightField
var regions: BiomeField
var roads: RoadNetwork
var vegetation: Vegetation
var ground_cover: CoverLayout
var roadside: RoadsideLayout
var presented: Dictionary = {}
const BuildQueue = preload("res://scripts/open_world/streaming/chunk_build_queue.gd")
const NodeCache = preload("res://scripts/open_world/streaming/chunk_node_cache.gd")
const Origin = preload("res://scripts/open_world/core/floating_origin.gd")
const DetailPolicy = preload("res://scripts/open_world/terrain/detail_policy.gd")
var origin = Origin.new()
var queue = BuildQueue.new()
var cache: NodeCache
var crown_medium: SphereMesh
var crown_far: SphereMesh
var trunk_mesh: CylinderMesh
var crown_mesh: SphereMesh
var trunk_mat: StandardMaterial3D
var crown_mats: Array[StandardMaterial3D] = []
var quality_level: int = 2
const Prediction = preload("res://scripts/open_world/streaming/chunk_prediction.gd")
var prediction = Prediction.new()
var last_center: Vector2i = Vector2i(2147483647,2147483647)

func setup(model: WorldModel) -> void:
	assert(world==null)
	world = model
	cache = NodeCache.new(4 if OS.has_feature("mobile") else 8)
	field = HeightField.new(world.world_seed)
	regions = BiomeField.new(world.world_seed)
	roads = RoadNetwork.new(world.world_seed)
	vegetation = Vegetation.new(world.world_seed)
	ground_cover = CoverLayout.new(world.world_seed)
	roadside = RoadsideLayout.new(world.world_seed)
	trunk_mesh = CylinderMesh.new()
	trunk_mesh.top_radius = 0.13
	trunk_mesh.bottom_radius = 0.24
	trunk_mesh.height = 1.0
	trunk_mesh.radial_segments = 7
	crown_mesh = SphereMesh.new()
	crown_mesh.radius = 0.5
	crown_mesh.height = 1.0
	crown_mesh.radial_segments = 12
	crown_mesh.rings = 6
	crown_medium = SphereMesh.new()
	crown_medium.radius = 0.5
	crown_medium.height = 1.0
	crown_medium.radial_segments = 6
	crown_medium.rings = 3
	crown_far = SphereMesh.new()
	crown_far.radius = 0.5
	crown_far.height = 1.0
	crown_far.radial_segments = 4
	crown_far.rings = 2
	trunk_mat = BuildingVisual.material_for(Color("#51473b"))
	for tint in [Color("#4d6545"),Color("#65734a"),Color("#3e5941")]:
		crown_mats.append(BuildingVisual.material_for(tint))

func sync_at(position_2d: Vector2,budget: int = 2,time_usec: int = 0) -> void:
	var center: Vector2i = Grid.cell_at(position_2d)
	var expected: int = (world.radius*2+1)*(world.radius*2+1)
	if center==last_center and presented.size()==expected and world.active.size()==expected:
		queue.last_built = 0
		queue.last_usec = 0
		return
	last_center = center
	var started: int = Time.get_ticks_usec()
	world.stream(position_2d,budget)
	for cell in presented.keys():
		if not world.active.has(cell):
			var node: Node3D = presented[cell]
			remove_child(node)
			cache.store(cell,node)
			presented.erase(cell)
	queue.refresh(world.active,presented,center)
	queue.run(budget,time_usec,started,func(cell: Vector2i) -> void:
		present_cell(cell,world.active[cell]))
	for cell in presented:
		apply_lod(cell,DetailPolicy.tier(cell,center))

func recenter(local: Vector2) -> Vector2:
	var shift: Vector2 = origin.recenter(local)
	if shift!=Vector2.ZERO:
		for cell in presented:
			presented[cell].position = origin.chunk_local(cell)
	return shift

func set_quality(value: int) -> void:
	quality_level = clampi(value,0,2)
	for cell in presented:
		var chunk: Node3D = presented[cell]
		var tier: int = int(chunk.get_meta("lod",0))
		chunk.set_meta("lod",-1)
		apply_lod(cell,tier)

func apply_lod(cell: Vector2i,tier: int) -> void:
	var chunk: Node3D = presented[cell]
	if int(chunk.get_meta("lod",-1))==tier: return
	chunk.set_meta("lod",tier)
	for child in chunk.get_children():
		if child.has_meta("building_id"):
			child.set_detail(tier==DetailPolicy.NEAR and quality_level>0)
		elif child.has_meta("roadside_prop"):
			child.set_detail(maxi(tier,1 if quality_level==0 else 0))
		elif child.has_meta("ground_cover"):
			child.set_detail(tier,[0.55,0.80,1.0][quality_level])
		elif child.has_meta("tree_crown"):
			var crown: MeshInstance3D = child.get_meta("tree_crown")
			crown.mesh = crown_mesh if tier==DetailPolicy.NEAR and quality_level>0 else (crown_medium if tier==DetailPolicy.MEDIUM else crown_far)
			crown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if tier==DetailPolicy.NEAR and quality_level==2 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			for lobe in child.get_meta("tree_lobes",[]): lobe.visible = tier==DetailPolicy.NEAR and quality_level>0

func enable_prediction(value: bool) -> void:
	prediction.enabled = value

func predict(p: Vector2,direction: Vector2) -> void:
	if not prediction.enabled: return
	prediction.poll()
	if direction.length_squared()<0.05: return
	var center: Vector2i = Grid.cell_at(p)
	var ahead: Vector2i = Grid.cell_at(p+direction.normalized()*20.0)
	if ahead==center: return
	var candidates: Array[Vector2i] = []
	for x in range(-world.radius,world.radius+1):
		for y in range(-world.radius,world.radius+1):
			var cell: Vector2i = ahead+Vector2i(x,y)
			if not world.active.has(cell) and not cache.entries.has(cell) and not prediction.ready.has(cell): candidates.append(cell)
	candidates.sort_custom(func(a: Vector2i,b: Vector2i) -> bool: return (a-ahead).length_squared()<(b-ahead).length_squared())
	if not candidates.is_empty(): prediction.request(world.world_seed,candidates[0])

func _exit_tree() -> void:
	prediction.stop()
	if cache!=null: cache.clear()

func present_cell(cell: Vector2i,data: Dictionary) -> void:
	var reused: Node3D = cache.take(cell)
	if reused!=null:
		add_child(reused)
		reused.position = origin.chunk_local(cell)
		presented[cell] = reused
		reused.set_meta("lod",-1)
		return
	var prepared: Dictionary = prediction.take(cell)
	var chunk = TerrainChunk.new()
	chunk.name = "Chunk_%d_%d" % [cell.x,cell.y]
	add_child(chunk)
	chunk.setup(prepared.mesh if prepared.has("mesh") else Builder.build(field,cell,regions,roads))
	chunk.position = origin.chunk_local(cell)
	presented[cell] = chunk
	var buildings: Array = data.buildings
	for descriptor in buildings:
		var building = BuildingVisual.new()
		chunk.add_child(building)
		building.setup(descriptor)
		building.set_meta("building_id",descriptor.id)
		var footprint: Vector2 = descriptor.footprint
		var bottom: float = float(descriptor.foundation_y)-float(descriptor.floor_y)
		var top: float = float(descriptor.height)
		# Solid exterior until traversable interiors are implemented.
		add_solid(building,Vector3(0,(bottom+top)*0.5,0),Vector3(footprint.x,top-bottom,footprint.y),"Building")
	var trees: Array[Dictionary] = prepared.trees if prepared.has("trees") else vegetation.describe(cell,buildings)
	chunk.set_meta("trees",trees)
	for tree in trees: make_tree(chunk,cell,tree)
	var props: Array[Dictionary] = prepared.props if prepared.has("props") else roadside.describe(cell,buildings,trees)
	chunk.set_meta("roadside_props",props)
	for descriptor in props:
		var prop = RoadsideVisual.new()
		chunk.add_child(prop)
		prop.setup(cell,descriptor)
	var cover_data: Dictionary = prepared.cover if prepared.has("cover") else ground_cover.describe(cell,buildings,trees,props)
	chunk.set_meta("cover_data",cover_data)
	var cover = CoverVisual.new()
	chunk.add_child(cover)
	cover.setup(cell,cover_data)

func add_solid(parent: Node3D,center: Vector3,size: Vector3,label: String) -> void:
	var body = StaticBody3D.new()
	body.set_meta("kind",label)
	body.position = center
	var collision = CollisionShape3D.new()
	var shape = BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)
	parent.add_child(body)

func make_tree(chunk: Node3D,cell: Vector2i,data: Dictionary) -> void:
	var local: Vector2 = data.position-Vector2(cell)*Grid.CHUNK_SIZE
	var tree = Node3D.new()
	tree.position = Vector3(local.x,float(data.ground)-0.15,local.y)
	chunk.add_child(tree)
	var height: float = data.height
	var trunk_height: float = height*0.68
	var trunk = MeshInstance3D.new()
	trunk.mesh = trunk_mesh
	trunk.material_override = trunk_mat
	trunk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	trunk.scale.y = trunk_height
	trunk.position.y = trunk_height*0.5
	tree.add_child(trunk)
	var crown = MeshInstance3D.new()
	crown.mesh = crown_mesh
	crown.material_override = crown_mats[int(data.variant)]
	crown.position.y = height*0.72
	var profile: Vector3 = [Vector3(0.60,0.61,0.56),Vector3(0.48,0.79,0.46),Vector3(0.70,0.48,0.64)][int(data.variant)]
	crown.scale = profile*height
	tree.add_child(crown)
	tree.set_meta("tree_crown",crown)
	add_solid(tree,Vector3(0,trunk_height*0.5,0),Vector3(0.45,trunk_height,0.45),"Tree")
	var lobes: Array[MeshInstance3D] = []
	var rng = RandomNumberGenerator.new()
	rng.seed = hash(data.id)
	for i in range(2):
		var lobe = MeshInstance3D.new()
		lobe.mesh = crown_medium
		lobe.material_override = crown_mats[(int(data.variant)+i+1)%crown_mats.size()]
		var angle: float = rng.randf_range(0.0,TAU)+i*PI
		lobe.position = Vector3(cos(angle)*height*0.19,height*(0.69+0.09*i),sin(angle)*height*0.19)
		lobe.scale = Vector3(height*0.40,height*0.36,height*0.40)
		lobe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tree.add_child(lobe)
		lobes.append(lobe)
	tree.set_meta("tree_lobes",lobes)
