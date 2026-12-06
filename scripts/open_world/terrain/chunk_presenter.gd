extends Node3D
## Converts the existing logical active window into scene nodes.
## The world state is authoritative; this adapter never generates enemies.
const WorldModel = preload("res://scripts/open_world/chunk_world.gd")
const HeightField = preload("res://scripts/open_world/terrain/height_field.gd")
const BiomeField = preload("res://scripts/open_world/generation/biome_field.gd")
const RoadNetwork = preload("res://scripts/open_world/generation/road_network.gd")
const SeaWall = preload("res://scripts/open_world/terrain/sea_wall.gd")
const Builder = preload("res://scripts/open_world/terrain/chunk_mesh.gd")
const TerrainChunk = preload("res://scripts/open_world/terrain/terrain_chunk.gd")
const Surfaces = preload("res://scripts/open_world/terrain/surface_library.gd")
const FireScar = preload("res://scripts/open_world/terrain/fire_scar.gd")
const TownDressing = preload("res://scripts/open_world/terrain/town_dressing.gd")
const TwoStoreyFacadeBatch = preload("res://scripts/open_world/terrain/house_two_storey_preview.gd")
const ScaleAssembly = preload("res://scripts/open_world/scale/scale_assembly.gd")
const SCALE = preload("res://resources/open_world/scale_v3.tres")
const ArchitectureDetail = preload("res://scripts/open_world/terrain/architectural_detail.gd")
const BuildingVisual = preload("res://scripts/open_world/terrain/building_visual.gd")
const OpenForecourt = preload("res://scripts/open_world/terrain/open_forecourt.gd")
const CampusPaths=preload("res://scripts/open_world/terrain/campus_paths.gd")
const UrbanAccess=preload("res://scripts/open_world/terrain/urban_access.gd")
const District=preload("res://scripts/open_world/generation/district_blocks.gd")
const Grade=preload("res://scripts/open_world/terrain/foundation_grade.gd")
const Foot=preload("res://scripts/open_world/terrain/foundation_footprint.gd")
const Vegetation = preload("res://scripts/open_world/generation/vegetation_layout.gd")
const CoverLayout = preload("res://scripts/open_world/generation/ground_cover_layout.gd")
const CoverVisual = preload("res://scripts/open_world/terrain/ground_cover_visual.gd")
const YardDressing = preload("res://scripts/open_world/terrain/yard_dressing.gd")
const RegionalYards = preload("res://scripts/open_world/terrain/residential_yards.gd")
const RoadsideLayout = preload("res://scripts/open_world/generation/roadside_layout.gd")
const RoadsideVisual = preload("res://scripts/open_world/terrain/roadside_visual.gd")
const RoadsideBatch = preload("res://scripts/open_world/terrain/roadside_batch.gd")
const Grid = preload("res://scripts/open_world/core/chunk_coordinates.gd")
var world: WorldModel
var field: HeightField
var regions: BiomeField
var roads: RoadNetwork
var vegetation: Vegetation
var ground_cover: CoverLayout
var roadside: RoadsideLayout
var presented: Dictionary = {}
# Shared structures are never stored in the per-chunk node cache.
var shared_nodes:Dictionary={}
var shared_hosts:Dictionary={}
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
var crown_mesh: ArrayMesh
var crown_alt: ArrayMesh
const Art = preload("res://scripts/open_world/terrain/vegetation_art.gd")
const Illustrated = preload("res://scripts/open_world/terrain/illustrated_foliage.gd")
const Scenery = preload("res://scripts/open_world/terrain/scenery_assets.gd")
var palm_mesh: ArrayMesh
const Palm = preload("res://scripts/open_world/terrain/palm_mesh.gd")
var trunk_mat: StandardMaterial3D
var crown_mats: Array[StandardMaterial3D] = []
var solid_shapes: Dictionary = {}
var quality_level: int = 2
# Automatic frame-rate adaptation must not change visible geometry. Explicit
# user presets may alter the composition; automatic changes affect effects.
var geometry_quality: int = 2
var lod_transitions: int = 0
var lod_updates: int = 0
const Prediction = preload("res://scripts/open_world/streaming/chunk_prediction.gd")
var prediction = Prediction.new()
const BuildingCluster = preload("res://scripts/open_world/terrain/building_cluster.gd")
var staged: Dictionary = {}
var stage_peak_usec: int = 0
var stage_peak_phase: int = -1
var stage_peak_cell: Vector2i
var completed_stages: int = 0
# Opt-in bounded CPU profiler.
var stream_profile_enabled:bool=false
var stream_profile:Dictionary={}
func record_stream_cost(label:String,usec:int)->void:
	if not stream_profile_enabled:return
	if not stream_profile.has(label):stream_profile[label]={"count":0,"total_usec":0,"max_usec":0,"samples":[]}
	var row:Dictionary=stream_profile[label]
	row.count+=1
	row.total_usec+=usec
	row.max_usec=maxi(row.max_usec,usec)
	if row.samples.size()<4096:row.samples.append(usec)
func stream_profile_report()->Dictionary:
	var report:Dictionary={}
	for label in stream_profile:
		var row:Dictionary=stream_profile[label]
		var samples:Array=row.samples.duplicate()
		samples.sort()
		report[label]={"count":row.count,"total_ms":row.total_usec/1000.0,"max_ms":row.max_usec/1000.0,"p95_ms":samples[ceili(samples.size()*0.95)-1]/1000.0}
	return report

var last_center: Vector2i = Vector2i(2147483647,2147483647)
var last_focus: Vector2 = Vector2.ZERO
var last_detail_focus: Vector2 = Vector2(INF,INF)
var view_range: float = DetailPolicy.MIN_VIEW_RANGE
const LOD_MOVE_STEP: float = 0.75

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
	Art.mesh_for("tree")
	Art.mesh_for("tree_alt")
	crown_mesh = Illustrated.crown(712)
	crown_alt = Illustrated.crown(419)
	palm_mesh = Palm.build()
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
	trunk_mat = Surfaces.material("bark",Color("#77634e"))
	for tint in [Color("#4d6545"),Color("#65734a"),Color("#3e5941")]:
		var foliage: StandardMaterial3D = Surfaces.material("leaves",tint)
		foliage.vertex_color_use_as_albedo = true
		foliage.metallic_specular = 0.10
		crown_mats.append(foliage)
	crown_mats[2].cull_mode = BaseMaterial3D.CULL_DISABLED

func configure_view(ortho_size: float,aspect: float) -> void:
	var requested: float = DetailPolicy.protected_radius(ortho_size,aspect)
	if absf(requested-view_range)>0.25:
		view_range = requested
		last_detail_focus = Vector2(INF,INF)

func update_distance_lod(focus: Vector2,force: bool = false) -> void:
	if not force and focus.distance_squared_to(last_detail_focus)<LOD_MOVE_STEP*LOD_MOVE_STEP: return
	last_detail_focus = focus
	lod_updates += 1
	for cell in presented:
		var chunk: Node3D = presented[cell]
		var previous: int = int(chunk.get_meta("lod",-1))
		apply_lod(cell,DetailPolicy.visual_tier(cell,focus,previous,view_range))

func sync_at(position_2d: Vector2,budget: int = 2,time_usec: int = 0) -> void:
	last_focus = position_2d
	var center: Vector2i = Grid.cell_at(position_2d)
	var expected: int = world.expected_chunks(position_2d)
	if center==last_center and presented.size()==expected and world.active.size()==expected:
		update_distance_lod(position_2d)
		queue.last_built = 0
		queue.last_usec = 0
		return
	last_center = center
	var started: int = Time.get_ticks_usec()
	world.stream(position_2d,budget)
	if stream_profile_enabled:record_stream_cost("world_data",Time.get_ticks_usec()-started)
	var mark:int=Time.get_ticks_usec() if stream_profile_enabled else 0
	for cell in presented.keys():
		if not world.active.has(cell):
			var node: Node3D = presented[cell]
			for id in shared_hosts.keys():
				if shared_hosts[id]!=cell:continue
				var building:Node3D=shared_nodes[id]
				building.reparent(self,true)
				shared_hosts.erase(id)
			remove_child(node)
			cache.store(cell,node)
			presented.erase(cell)
	if stream_profile_enabled:
		record_stream_cost("eviction",Time.get_ticks_usec()-mark)
		mark=Time.get_ticks_usec()
	queue.refresh(world.active,presented,center)
	if stream_profile_enabled:
		record_stream_cost("queue_refresh",Time.get_ticks_usec()-mark)
		mark=Time.get_ticks_usec()
	if prediction.enabled:
		build_staged(started,time_usec,budget)
	else:
		queue.run(budget,time_usec,started,func(cell: Vector2i) -> void:
			present_cell(cell,world.active[cell]))
	if stream_profile_enabled:
		record_stream_cost("construction",Time.get_ticks_usec()-mark)
		mark=Time.get_ticks_usec()
	sync_shared_buildings()
	if stream_profile_enabled:
		record_stream_cost("shared_buildings",Time.get_ticks_usec()-mark)
		mark=Time.get_ticks_usec()
	update_distance_lod(position_2d)
	if stream_profile_enabled:
		record_stream_cost("lod",Time.get_ticks_usec()-mark)
		record_stream_cost("sync_total",Time.get_ticks_usec()-started)

func sync_shared_buildings()->void:
	var wanted:Dictionary={}
	for cell in presented:
		for lot in world.active[cell].buildings:
			if not lot.has("shared_cells"):continue
			if not wanted.has(lot.id) or cell==lot.cell:wanted[lot.id]={"lot":lot,"host":cell}
	for id in shared_nodes.keys():
		if wanted.has(id):continue
		var old:Node3D=shared_nodes[id]
		old.get_parent().remove_child(old)
		old.queue_free()
		shared_nodes.erase(id)
		shared_hosts.erase(id)
	for id in wanted:
		var record:Dictionary=wanted[id]
		var host:Vector2i=record.host
		var chunk:Node3D=presented[host]
		if not shared_nodes.has(id):
			var descriptor:Dictionary=record.lot.duplicate()
			descriptor.cell=host
			# Exactly one instance, positioned from canonical world coordinates.
			add_building(chunk,descriptor,true)
			var node:Node3D=chunk.get_child(chunk.get_child_count()-1)
			assert(node.get_meta("building_id","")==id)
			node.set_meta("shared_structure",true)
			shared_nodes[id]=node
		elif shared_nodes[id].get_parent()!=chunk:
			var node:Node3D=shared_nodes[id]
			node.reparent(chunk,true)
		shared_hosts[id]=host

func recenter(local: Vector2) -> Vector2:
	var shift: Vector2 = origin.recenter(local)
	if shift!=Vector2.ZERO:
		for cell in presented:
			presented[cell].position = origin.chunk_local(cell)
		if not staged.is_empty(): staged.node.position = origin.chunk_local(staged.cell)
	return shift

func set_quality(value: int,keep_geometry: bool = false) -> void:
	var next_quality: int = clampi(value,0,2)
	var next_geometry: int = geometry_quality if keep_geometry else next_quality
	if quality_level==next_quality and geometry_quality==next_geometry: return
	quality_level = next_quality
	geometry_quality = next_geometry
	for cell in presented:
		var chunk: Node3D = presented[cell]
		var tier: int = int(chunk.get_meta("lod",0))
		chunk.set_meta("lod",-1)
		apply_lod(cell,tier)

func apply_lod(cell: Vector2i,tier: int) -> void:
	var chunk: Node3D = presented[cell]
	var previous: int = int(chunk.get_meta("lod",-1))
	if previous==tier: return
	if previous>=0: lod_transitions += 1
	chunk.set_meta("lod",tier)
	chunk.set_meta("camera_lod_revision",int(chunk.get_meta("camera_lod_revision",0))+1)
	# Identical static surfaces are batched at all distances. Near-only
	# decoration remains independent; no facade replacement at a boundary.
	RoadsideBatch.restore(chunk)
	BuildingCluster.set_far(chunk,not chunk.get_meta("camera_cluster_split",false))
	for child in chunk.get_children():
		if child.has_meta("building_id") and child is BuildingVisual:
			child.set_detail(tier==DetailPolicy.NEAR and geometry_quality>0)
		elif child.has_meta("building_id") and child is ScaleAssembly:
			child.set_world_detail(tier==DetailPolicy.NEAR and geometry_quality>0)
		elif child.has_meta("roadside_prop"):
			child.set_detail(maxi(tier,1 if geometry_quality==0 else 0))
		elif child.has_meta("ground_cover"):
			child.set_detail(tier,[0.55,0.80,1.0][geometry_quality])
		elif child.has_meta("yard_dressing"):
			child.set_detail(tier,geometry_quality)
		elif child.has_meta("art_tree") and child is MeshInstance3D:
			child.mesh = child.get_meta("near_mesh",child.mesh) if tier<DetailPolicy.FAR and geometry_quality>0 else child.get_meta("far_mesh",child.mesh)
		elif child.has_meta("authored_tree_batch"):
			child.visible = tier==DetailPolicy.NEAR and geometry_quality>0 or tier==DetailPolicy.MEDIUM and geometry_quality==2
			child.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if tier==DetailPolicy.NEAR and quality_level==2 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif child.has_meta("tree_trunks_batch"):
			child.visible = not bool(child.get_meta("replaced",false)) or tier==DetailPolicy.FAR or geometry_quality==0 or (tier==DetailPolicy.MEDIUM and geometry_quality<2)
		elif child.has_meta("tree_crowns_batch"):
			var crown: MultiMeshInstance3D = child
			var near_mesh: Mesh = crown.get_meta("near_mesh",crown_mesh)
			# A palm crown is already a small mesh: never replace it with a sphere.
			crown.multimesh.mesh = near_mesh if near_mesh==palm_mesh or (tier<DetailPolicy.FAR and geometry_quality>0) else (crown_medium if tier==DetailPolicy.MEDIUM else crown_far)
			crown.visible = not bool(crown.get_meta("replaced",false)) or tier==DetailPolicy.FAR or geometry_quality==0 or (tier==DetailPolicy.MEDIUM and geometry_quality<2)
			crown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if tier==DetailPolicy.NEAR and quality_level==2 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif child.has_meta("tree_lobes_batch"):
			child.visible = tier<DetailPolicy.FAR and geometry_quality>0 and (not bool(child.get_meta("replaced",false)) or (tier==DetailPolicy.MEDIUM and geometry_quality<2))

	RoadsideBatch.prepare(chunk)

## Sample once per diagnostic second, not per render frame.
func visibility_stats(focus: Vector2) -> Dictionary:
	var tiers: Array[int] = [0,0,0]
	var protected_misses: int = 0
	var batched_facades: int = 0
	var visible_cover: int = 0
	for cell in presented:
		var chunk: Node3D = presented[cell]
		var tier: int = int(chunk.get_meta("lod",-1))
		if tier>=0 and tier<=2: tiers[tier] += 1
		if DetailPolicy.distance_to_cell(cell,focus)<=view_range and tier!=DetailPolicy.NEAR: protected_misses += 1
		for batch in chunk.get_meta("building_cluster_batches",[]):
			if batch.visible: batched_facades += 1
		for child in chunk.get_children():
			if child.has_meta("ground_cover"):
				for batch in child.batches.values():
					if batch.visible: visible_cover += maxi(0,batch.multimesh.visible_instance_count)
	return {"tiers":tiers,"protected_misses":protected_misses,"view_radius_m":snappedf(view_range,0.1),"updates":lod_updates,"transitions":lod_transitions,"geometry_quality":geometry_quality,"facade_batches":batched_facades,"cover_instances":visible_cover}

func enable_prediction(value: bool) -> void:
	prediction.enabled = value

func predict(p: Vector2,direction: Vector2,driving: bool = false) -> void:
	if not prediction.enabled: return
	prediction.poll()
	if not queue.pending.is_empty() or not staged.is_empty(): return
	# Speculation must never churn a full cache. Demand builds still request
	# the missing chunk and may evict unused preparations.
	if prediction.ready.size()>=Prediction.LIMIT: return
	if direction.length_squared()<0.05: return
	var center: Vector2i = Grid.cell_at(p)
	var ahead: Vector2i = Grid.cell_at(p+direction.normalized()*(48.0 if driving else 32.0))
	if ahead==center: return
	var candidates: Array[Vector2i] = []
	for x in range(-world.radius,world.radius+1):
		for y in range(-world.radius,world.radius+1):
			var cell: Vector2i = ahead+Vector2i(x,y)
			if world.permits(cell) and not world.active.has(cell) and not cache.entries.has(cell) and not prediction.ready.has(cell): candidates.append(cell)
	candidates.sort_custom(func(a: Vector2i,b: Vector2i) -> bool: return (a-ahead).length_squared()<(b-ahead).length_squared())
	if not candidates.is_empty(): prediction.request(world.world_seed,candidates[0],world.profile)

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
		apply_lod(cell,DetailPolicy.visual_tier(cell,last_focus,-1,view_range))
		return
	var prepared: Dictionary = prediction.take(cell)
	var chunk = TerrainChunk.new()
	chunk.name = "Chunk_%d_%d" % [cell.x,cell.y]
	add_child(chunk)
	chunk.setup(prepared.mesh if prepared.has("mesh") else Builder.build(field,cell,regions,roads,world.profile,data.buildings))
	chunk.position = origin.chunk_local(cell)
	if world.profile!=null: SeaWall.decorate(chunk,cell,world.profile.bounds,add_solid)
	presented[cell] = chunk
	var buildings: Array = data.buildings
	var streets:Array=data.get("secondary_streets",[])
	UrbanAccess.add(chunk,cell,buildings,field)
	UrbanAccess.add_streets(chunk,cell,streets,field)
	UrbanAccess.add_properties(chunk,cell,world,field)
	for descriptor in buildings: add_building(chunk,descriptor)
	if data.town:
		TownDressing.decorate(chunk,cell,data,field,roads)
		finalize_architecture_shadows(chunk)
		add_cover(chunk,cell,prepared.cover if prepared.has("cover") and not prepared.cover.is_empty() else TownDressing.cover_layout(cell,data,field,roads,world.world_seed))
		add_yard_dressing(chunk,cell,buildings,chunk.get_meta("art_trees",[]),chunk.get_meta("roadside_props",[]))
		apply_lod(cell,DetailPolicy.visual_tier(cell,last_focus,-1,view_range))
		return
	var environment:Array=District.environment(buildings,streets)
	var trees: Array[Dictionary] = prepared.trees if prepared.has("trees") else vegetation.describe(cell,environment)
	trees=adjusted_records(chunk,trees)
	chunk.set_meta("trees",trees)
	for tree in trees: make_tree(chunk,cell,tree)
	build_tree_batches(chunk,cell,trees)
	var props: Array[Dictionary] = prepared.props if prepared.has("props") else roadside.describe(cell,environment,trees)
	props=adjusted_records(chunk,props)
	chunk.set_meta("roadside_props",props)
	for descriptor in props: add_prop(chunk,cell,descriptor)
	var cover_data: Dictionary = prepared.cover if prepared.has("cover") else ground_cover.describe(cell,environment,trees,props)
	add_cover(chunk,cell,cover_data)
	add_yard_dressing(chunk,cell,environment,trees,props)
	finalize_architecture_shadows(chunk)
	BuildingCluster.prepare(chunk)
	apply_lod(cell,DetailPolicy.visual_tier(cell,last_focus,-1,view_range))

## Sample the exact refined physical surface for actors on a graded lot.
func finalize_architecture_shadows(chunk:Node3D)->void:
	for child in chunk.get_children():
		if child is ScaleAssembly:
			child.set_secondary_shadows(false,1.4)
			var shell:Node3D=child.get_node_or_null("CasaDosPlantas")
			if shell!=null:
				TwoStoreyFacadeBatch.prepare_facade_batches(shell)

func surface_height_at(p:Vector2)->float:
	var cell:Vector2i=Grid.cell_at(p)
	var chunk:Node3D=presented.get(cell)
	if chunk!=null:
		var y:float=Grade.sample(chunk.get_meta("grade_tiles",{}),Vector2(cell)*Grid.CHUNK_SIZE,p)
		if is_finite(y):return y
	return field.height_at(p.x,p.y)

func adjusted_records(chunk:Node3D,records:Array)->Array[Dictionary]:
	var result:Array[Dictionary]=[]
	for record in records:result.append(Grade.adjust_record(chunk,field,record))
	return result

func add_solid(parent: Node3D,center: Vector3,size: Vector3,label: String) -> void:
	var body = StaticBody3D.new()
	body.set_meta("kind",label)
	body.position = center
	var collision = CollisionShape3D.new()
	if not solid_shapes.has(size):
		var shape = BoxShape3D.new()
		shape.size = size
		if solid_shapes.size()<128: solid_shapes[size] = shape
		collision.shape = shape
	else: collision.shape = solid_shapes[size]
	body.add_child(collision)
	parent.add_child(body)

func make_tree(chunk: Node3D,cell: Vector2i,data: Dictionary) -> void:
	var local: Vector2 = data.position-Vector2(cell)*Grid.CHUNK_SIZE
	var body: StaticBody3D = chunk.get_node_or_null("TreeCollision")
	if body==null:
		body = StaticBody3D.new()
		body.name = "TreeCollision"
		body.set_meta("tree_collision",true)
		chunk.add_child(body)
	var trunk_height: float = float(data.height)*0.68
	var size = Vector3(0.45,trunk_height,0.45)
	var collision = CollisionShape3D.new()
	var shape = BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	collision.position = Vector3(local.x,float(data.ground)-0.15+trunk_height*0.5,local.y)
	body.add_child(collision)

func tree_batch(chunk: Node3D,mesh: Mesh,material: Material,transforms: Array[Transform3D],kind: String,replaced: bool = false) -> void:
	if transforms.is_empty(): return
	var mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in range(transforms.size()):
		mm.set_instance_transform(i,transforms[i])
	var node = MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.set_meta(kind,true)
	node.set_meta("near_mesh",mesh)
	# Immutable CPU transforms also avoid synchronous renderer readback.
	node.set_meta("camera_tree_transforms",transforms.duplicate())
	node.set_meta("replaced",replaced)
	chunk.add_child(node)

func build_tree_batches(chunk: Node3D,cell: Vector2i,trees: Array) -> void:
	var trunks: Array[Transform3D] = []
	var palm_trunks: Array[Transform3D] = []
	var tree_mesh: ArrayMesh = Scenery.mesh_for("tree")
	if tree_mesh==null: tree_mesh = Art.mesh_for("tree")
	var pine_mesh: ArrayMesh = Scenery.mesh_for("pine")
	var imported: bool = tree_mesh!=null and pine_mesh!=null
	var authored: Array = [[],[]]
	var crowns: Array = [[],[],[]]
	var lobes: Array = [[],[],[]]
	for data in trees:
		var local: Vector2 = data.position-Vector2(cell)*Grid.CHUNK_SIZE
		var base = Vector3(local.x,float(data.ground)-0.15,local.y)
		var height: float = data.height
		var variant: int = data.variant
		var trunk_height: float = height*0.68
		var trunk_transform = Transform3D(Basis.from_scale(Vector3(1,trunk_height,1)),base+Vector3(0,trunk_height*0.5,0))
		if variant==2: palm_trunks.append(trunk_transform)
		else: trunks.append(trunk_transform)
		var profile: Vector3 = [Vector3(0.60,0.61,0.56),Vector3(0.48,0.79,0.46),Vector3(0.70,0.48,0.64)][variant]
		var yaw: float = float(posmod(hash(data.id),360))*PI/180.0
		crowns[variant].append(Transform3D(Basis(Vector3.UP,yaw).scaled(profile*height),base+Vector3(0,height*0.75,0)))
		if variant==2: continue
		if imported: authored[variant].append(Transform3D(Basis(Vector3.UP,yaw).scaled(Vector3.ONE*height),Vector3(local.x,float(data.ground)-0.08,local.y)))
		var rng = RandomNumberGenerator.new()
		rng.seed = hash(data.id)
		for i in range(4):
			var angle: float = rng.randf_range(-0.28,0.28)+i*TAU/4.0+yaw
			var radius: float = height*rng.randf_range(0.15,0.23)
			var offset = Vector3(cos(angle)*radius,height*rng.randf_range(0.65,0.90),sin(angle)*radius)
			var lobe_scale: float = height*rng.randf_range(0.29,0.44)
			lobes[variant].append(Transform3D(Basis(Vector3.UP,angle).scaled(Vector3(lobe_scale,lobe_scale*0.85,lobe_scale)),base+offset))
	tree_batch(chunk,trunk_mesh,trunk_mat,trunks,"tree_trunks_batch",imported)
	tree_batch(chunk,trunk_mesh,trunk_mat,palm_trunks,"tree_trunks_batch")
	if imported:
		for i in range(2):
			var transforms: Array[Transform3D] = []
			transforms.assign(authored[i])
			tree_batch(chunk,tree_mesh if i==0 else pine_mesh,null,transforms,"authored_tree_batch")
	for variant in range(3):
		var crown_transforms: Array[Transform3D] = []
		crown_transforms.assign(crowns[variant])
		tree_batch(chunk,palm_mesh if variant==2 else (crown_mesh if variant==0 else crown_alt),crown_mats[variant],crown_transforms,"tree_crowns_batch",imported and variant!=2)
		var lobe_transforms: Array[Transform3D] = []
		lobe_transforms.assign(lobes[variant])
		tree_batch(chunk,crown_mesh,crown_mats[variant],lobe_transforms,"tree_lobes_batch",imported)

func sync_incidents(records: Dictionary) -> void:
	for site in records:
		var record: Dictionary = records[site]
		var chunk: Node3D = presented.get(record.cell)
		if chunk==null: continue
		for child in chunk.get_children():
			if child.get_meta("building_id","")!=site: continue
			var scar: Node3D = child.get_node_or_null("FireScar")
			if scar==null:
				for descriptor in world.active[record.cell].buildings:
					if descriptor.id!=site: continue
					scar = FireScar.new()
					scar.name = "FireScar"
					child.add_child(scar)
					var facade: Dictionary = descriptor
					if descriptor.get("scale_v3",false):
						facade = descriptor.duplicate()
						var size: Vector3 = SCALE.dimensions(descriptor.kind,descriptor.variant)
						facade["facing"] = Vector2.DOWN
						facade["footprint"] = Vector2(size.x,size.z)
					scar.setup(facade)
					break
			if scar!=null: scar.set_burning(not record.burned)
			break

func add_building(chunk: Node3D,descriptor: Dictionary,shared_instance:bool=false) -> void:
	if descriptor.has("shared_cells") and not shared_instance:return
	if descriptor.get("scale_v3",false):
		var assembly := ScaleAssembly.new()
		chunk.add_child(assembly)
		assembly.setup(SCALE,descriptor.kind,descriptor.variant)
		var at: Vector2 = descriptor.position-Vector2(descriptor.cell)*Grid.CHUNK_SIZE
		assembly.position = Vector3(at.x,descriptor.floor_y,at.y)
		assembly.rotation.y = descriptor.yaw
		assembly.set_meta("building_id",descriptor.id)
		var foundation: float = descriptor.floor_y-descriptor.foundation_y
		var size: Vector3 = SCALE.dimensions(descriptor.kind,descriptor.variant)
		# Retain the previous physical foundation exactly. Its visible
		# pieces are inset beneath the actual wall union, not the lot.
		assembly.solid(Vector3(size.x,foundation,size.z),Vector3(0,-foundation*0.5,0))
		for rect in Foot.assembly_rects(descriptor.kind,size):
			var center:Vector2=rect.get_center()
			assembly.block(Vector3(center.x,-foundation*0.5,center.y),Vector3(rect.size.x,foundation,rect.size.y),Color("#776c58"),false)
		assembly.apply_world_finish()
		if descriptor.kind in ["house","shop","warehouse","church","clinic","school"]:
			var detail = ArchitectureDetail.new()
			assembly.add_child(detail)
			detail.setup(descriptor,true)
			assembly.world_detail = detail
		# Shared structures have no later town decoration pass.
		if shared_instance: assembly.set_secondary_shadows(false,1.4)
		return
	var building = BuildingVisual.new()
	chunk.add_child(building)
	building.setup(descriptor)
	building.set_meta("building_id",descriptor.id)
	if descriptor.has("campus_id"):
		building.set_meta("campus_id",descriptor.campus_id)
		building.set_meta("campus_wing",descriptor.campus_wing)
		CampusPaths.add(chunk,descriptor,field)
	if descriptor.get("external_asset","")=="vinish_fuel" and OpenForecourt.attach(building,descriptor,add_solid):
		return
	var footprint: Vector2 = descriptor.footprint
	var bottom: float = float(descriptor.foundation_y)-float(descriptor.floor_y)
	var top: float = 5.92 if descriptor.get("regional_upper",false) else float(descriptor.height)
	add_solid(building,Vector3(0,(bottom+top)*0.5,0),Vector3(footprint.x,top-bottom,footprint.y),"Building")
	# Conservative solid occluder, opt-in only; compare CPU cost on target device.
	if bool(ProjectSettings.get_setting("rendering/occlusion_culling/use_occlusion_culling",false)):
		var shape = BoxOccluder3D.new()
		shape.size = Vector3(maxf(0.1,footprint.x-0.30),maxf(0.1,top-0.30),maxf(0.1,footprint.y-0.30))
		var occluder = OccluderInstance3D.new()
		occluder.occluder = shape
		occluder.position.y = top*0.5
		building.add_child(occluder)

func add_prop(chunk: Node3D,cell: Vector2i,descriptor: Dictionary) -> void:
	var prop = RoadsideVisual.new()
	chunk.add_child(prop)
	prop.setup(cell,descriptor)

func add_yard_dressing(chunk: Node3D,cell: Vector2i,buildings: Array,trees: Array,props: Array) -> void:
	if buildings.is_empty() and props.is_empty(): return
	var dressing = YardDressing.new()
	chunk.add_child(dressing)
	var sampler:Callable=func(p:Vector2)->float:return Grade.chunk_height(chunk,field,p)
	dressing.setup(cell,world.world_seed,field,roads,buildings,trees,props,sampler)
	if world.active.has(cell) and not world.active[cell].town:
		RegionalYards.decorate(chunk,cell,{"buildings":buildings,"parcel_plan":world.active[cell].get("parcel_plan",{})},field,roads,trees,props,sampler)

func add_cover(chunk: Node3D,cell: Vector2i,data: Dictionary) -> void:
	if not chunk.get_meta("grade_tiles",{}).is_empty():
		data=data.duplicate()
		for key in data:
			if data[key] is Array:
				data[key]=adjusted_records(chunk,data[key])
	chunk.set_meta("cover_data",data)
	var cover = CoverVisual.new()
	chunk.add_child(cover)
	cover.setup(cell,data)

func build_staged(started: int,time_usec: int,budget: int) -> void:
	queue.last_built = 0
	prediction.poll()
	if not staged.is_empty() and not world.active.has(staged.cell):
		var abandoned: Node3D = staged.node
		remove_child(abandoned)
		abandoned.queue_free()
		staged.clear()
	if budget<=0: return
	# One stage per mobile physics tick; never promote an incomplete chunk.
	var limit: int = 1 if OS.has_feature("mobile") else 3
	for i in range(limit):
		if queue.last_built>=budget: break
		if i>0 and time_usec>0 and Time.get_ticks_usec()-started>=time_usec: break
		var phase: int = int(staged.get("phase",-1))
		var cell: Vector2i = staged.get("cell",queue.pending[0] if not queue.pending.is_empty() else Vector2i.ZERO)
		var before: int = Time.get_ticks_usec()
		if not advance_stage(): break
		var elapsed: int = Time.get_ticks_usec()-before
		if stream_profile_enabled:record_stream_cost("stage_%d"%phase,elapsed)
		if elapsed>stage_peak_usec:
			stage_peak_usec = elapsed
			stage_peak_phase = phase
			stage_peak_cell = cell
		completed_stages += 1
	prepare_next_pending()
	queue.total_built += queue.last_built
	queue.last_usec = Time.get_ticks_usec()-started
	queue.peak_usec = maxi(queue.peak_usec,queue.last_usec)

## Overlap the worker's pure data preparation with main-thread scene assembly.
## The head of the queue always wins; speculative data cannot evict demand.
func prepare_next_pending() -> void:
	if prediction.worker!=null or prediction.ready.size()>=Prediction.LIMIT: return
	for cell in queue.pending:
		if not staged.is_empty() and staged.cell==cell: continue
		if not world.active.has(cell) or presented.has(cell) or cache.entries.has(cell) or prediction.ready.has(cell): continue
		prediction.request(world.world_seed,cell,world.profile)
		return

func advance_stage() -> bool:
	if staged.is_empty():
		if queue.pending.is_empty(): return false
		var priority_cell: Vector2i = queue.pending[0]
		if presented.has(priority_cell):
			queue.pending.pop_front()
			return true
		if cache.entries.has(priority_cell):
			present_cell(priority_cell,world.active[priority_cell])
			queue.pending.pop_front()
			queue.last_built += 1
			return true
		var prepared: Dictionary = prediction.take(priority_cell)
		if prepared.is_empty():
			prediction.request(world.world_seed,priority_cell,world.profile)
			if prediction.worker!=null: return false
			# Thread unavailable: preserve playability with a synchronous fallback.
			prepared = Prediction.prepare(world.world_seed,priority_cell,world.profile)
		var priority_chunk = TerrainChunk.new()
		priority_chunk.name = "Chunk_%d_%d" % [priority_cell.x,priority_cell.y]
		priority_chunk.hide()
		add_child(priority_chunk)
		priority_chunk.setup(prepared.mesh)
		priority_chunk.position = origin.chunk_local(priority_cell)
		if world.profile!=null: SeaWall.decorate(priority_chunk,priority_cell,world.profile.bounds,add_solid)
		prepared.trees=adjusted_records(priority_chunk,prepared.trees)
		prepared.props=adjusted_records(priority_chunk,prepared.props)
		priority_chunk.set_meta("trees",prepared.trees)
		priority_chunk.set_meta("roadside_props",prepared.props)
		var streets:Array=world.active[priority_cell].get("secondary_streets",[])
		UrbanAccess.add(priority_chunk,priority_cell,world.active[priority_cell].buildings,field)
		UrbanAccess.add_streets(priority_chunk,priority_cell,streets,field)
		staged = {"cell":priority_cell,"node":priority_chunk,"data":prepared,"buildings":world.active[priority_cell].buildings,"phase":0,"index":0}
		return true
	var chunk: Node3D = staged.node
	var cell: Vector2i = staged.cell
	var index: int = staged.index
	if staged.phase==0:
		if index<staged.buildings.size():
			add_building(chunk,staged.buildings[index])
			staged.index += 1
		else:
			staged.phase = 1
			staged.index = 0
	elif staged.phase==1:
		if index<staged.data.trees.size():
			make_tree(chunk,cell,staged.data.trees[index])
			staged.index += 1
		else:
			staged.phase = 2
			staged.index = 0
	elif staged.phase==2:
		if index<staged.data.props.size():
			add_prop(chunk,cell,staged.data.props[index])
			staged.index += 1
		else:
			staged.phase = 3
	elif staged.phase==3:
		build_tree_batches(chunk,cell,staged.data.trees)
		staged.phase = 4
	elif staged.phase==4:
		add_cover(chunk,cell,staged.data.cover)
		staged.phase = 5
		return true
	elif staged.phase==5:
		if world.active[cell].town:
			var town_state:Dictionary=chunk.get_meta("c7_town_stage",{})
			var subphase:int=int(town_state.get("phase",0))
			var mark:int=Time.get_ticks_usec() if stream_profile_enabled else 0
			var done:bool=TownDressing.decorate_step(chunk,cell,world.active[cell],field,roads,town_state)
			if stream_profile_enabled:
				record_stream_cost("town_%d"%subphase,Time.get_ticks_usec()-mark)
				if town_state.has("last_building_job"):
					record_stream_cost("model_"+str(town_state.last_building_job),int(town_state.last_building_usec))
			town_state.erase("last_building_job")
			town_state.erase("last_building_usec")
			if not done:
				chunk.set_meta("c7_town_stage",town_state)
				return true
			chunk.remove_meta("c7_town_stage")
		else:
			var environment:Array=District.environment(staged.buildings,world.active[cell].get("secondary_streets",[]))
			add_yard_dressing(chunk,cell,environment,staged.data.trees,staged.data.props)
		staged.phase = 6
		return true
	elif staged.phase==6:
		if world.active[cell].town: add_yard_dressing(chunk,cell,staged.buildings,chunk.get_meta("art_trees",[]),chunk.get_meta("roadside_props",[]))
		staged.phase = 7
		return true
	else:
		# Apply after all authored replacements, before publishing the chunk.
		finalize_architecture_shadows(chunk)
		# Promotion after cross-building batching.
		BuildingCluster.prepare(chunk)
		presented[cell] = chunk
		apply_lod(cell,DetailPolicy.visual_tier(cell,last_focus,-1,view_range))
		chunk.show()
		queue.pending.erase(cell)
		queue.last_built += 1
		staged.clear()
	return true
