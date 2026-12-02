extends Node3D
## Shared imported foliage, bounded MultiMeshes and non-solid litter.
const Grid = preload("res://scripts/open_world/core/chunk_coordinates.gd")
static var shared_grass: ArrayMesh
static var shared_flowers: ArrayMesh
static var shared_shrub: ArrayMesh
static var shared_litter: ArrayMesh
static var litter_material: StandardMaterial3D
const Illustrated = preload("res://scripts/open_world/terrain/illustrated_foliage.gd")
const Nature = preload("res://scripts/open_world/terrain/nature_assets.gd")
static var foliage_material: ShaderMaterial
static var shrub_material: StandardMaterial3D
var batches: Dictionary = {}

static func triangle(builder: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,base: Color,tip: Color) -> void:
	builder.set_color(base)
	builder.add_vertex(a)
	builder.set_color(base)
	builder.add_vertex(b)
	builder.set_color(tip)
	builder.add_vertex(c)

static func make_tuft(flowers: bool) -> ArrayMesh:
	var builder = SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count: int = 15 if not flowers else 3
	for i in range(count):
		var angle: float = float(i)*TAU/float(count)
		var across = Vector3(cos(angle),0,sin(angle))
		var outward = Vector3(-sin(angle),0,cos(angle))
		var center: Vector3 = outward*(0.06+0.035*float(i%6))
		if not flowers:
			center += Vector3(cos(float(i%3)*TAU/3.0),0,sin(float(i%3)*TAU/3.0))*0.22
		var h: float = 0.36+0.055*float(posmod(i*3,7)) if not flowers else 0.40+0.04*i
		var wide: float = 0.047+0.010*float(i%3) if not flowers else 0.018
		var base = Color(0.29,0.40,0.23)
		var tip = Color.WHITE
		var middle: Vector3 = center+Vector3.UP*h*0.55+outward*0.045
		var top: Vector3 = center+Vector3.UP*h+outward*0.14
		triangle(builder,center-across*wide,center+across*wide,middle+across*wide*0.65,base,Color(0.82,0.88,0.70))
		triangle(builder,center-across*wide,middle+across*wide*0.65,middle-across*wide*0.65,base,Color(0.82,0.88,0.70))
		triangle(builder,middle-across*wide*0.65,middle+across*wide*0.65,top,Color(0.82,0.88,0.70),tip)
		if flowers:
			for j in range(5):
				var a: float = j*TAU/5.0
				var b: float = (j+1)*TAU/5.0
				triangle(builder,top,top+Vector3(cos(a)*0.075,0.03,sin(a)*0.075),top+Vector3(cos(b)*0.075,0.03,sin(b)*0.075),Color.WHITE,Color.WHITE)
	builder.generate_normals()
	return builder.commit()

static func prepare() -> void:
	if shared_grass!=null: return
	shared_grass = make_tuft(false)
	shared_flowers = make_tuft(true)
	foliage_material = ShaderMaterial.new()
	foliage_material.shader = preload("res://shaders/open_world_ground_cover.gdshader")
	shared_shrub = Illustrated.crown(902)
	shared_litter = make_litter()
	litter_material = StandardMaterial3D.new()
	litter_material.vertex_color_use_as_albedo = true
	litter_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	litter_material.roughness = 1.0
	shrub_material = StandardMaterial3D.new()
	shrub_material.vertex_color_use_as_albedo = true
	shrub_material.roughness = 0.97

## One small shared mesh: irregular angular stones, dry leaf shapes and a twig.
static func make_litter() -> ArrayMesh:
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng = RandomNumberGenerator.new()
	rng.seed = 19562
	for i in range(4):
		var c = Vector3(rng.randf_range(-0.45,0.45),0.02,rng.randf_range(-0.45,0.45))
		var radius: float = rng.randf_range(0.065,0.16)
		var tip: Vector3 = c+Vector3(0.02,radius*0.7,-0.01)
		for j in range(5):
			var a: float = j*TAU/5.0
			var b: float = (j+1)*TAU/5.0
			var tint: Color = Color("#777b72").darkened(float(j%3)*0.12)
			triangle(st,c+Vector3(cos(a),0,sin(a))*radius,c+Vector3(cos(b),0,sin(b))*radius,tip,tint,tint.lightened(0.16))
	for i in range(12):
		var c = Vector3(rng.randf_range(-0.65,0.65),0.018,rng.randf_range(-0.65,0.65))
		var d = Vector3(cos(i*2.39),0,sin(i*2.39))*rng.randf_range(0.06,0.14)
		var side = Vector3(-d.z,0,d.x)*0.36
		var tint: Color = [Color("#92754b"),Color("#b69b64"),Color("#62563c")][i%3]
		triangle(st,c-d,c+side,c+d,tint,tint.lightened(0.12))
		triangle(st,c-d,c+d,c-side,tint,tint.darkened(0.14))
	triangle(st,Vector3(-0.50,0.03,-0.16),Vector3(0.40,0.025,0.19),Vector3(0.43,0.055,0.12),Color("#514636"),Color("#76634c"))
	st.generate_normals()
	return st.commit()

func setup(cell: Vector2i,layout: Dictionary) -> void:
	prepare()
	Nature.prepare()
	set_meta("ground_cover",true)
	set_meta("imported_nature",Nature.complete())
	for kind in ["grass","shrubs","flowers"]:
		var records: Array = layout[kind]
		var mesh: Mesh = shared_grass if kind=="grass" else (shared_shrub if kind=="shrubs" else shared_flowers)
		var authored: ArrayMesh = Nature.mesh_for("Grass_Common_Short" if kind=="grass" else "Bush_Common") if kind!="flowers" else null
		if authored!=null: mesh = authored
		var mm = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = mesh
		var lobes: int = 3 if kind=="shrubs" and authored==null else 1
		mm.instance_count = records.size()*lobes
		var index: int = 0
		for record in records:
			var local: Vector2 = record.position-Vector2(cell)*Grid.CHUNK_SIZE
			var scale_factor: float = record.scale
			for lobe in range(lobes):
				var pos = Vector3(local.x,float(record.ground)-0.08,local.y)
				var size = Vector3.ONE*scale_factor
				if authored!=null:
					pos.y += 0.08
					if kind=="grass": size *= Vector3(1.10,0.85,1.10)
				elif kind=="shrubs":
					var angle: float = float(record.angle)+lobe*TAU/3.0
					pos += Vector3(cos(angle)*0.32,0.27+0.08*lobe,sin(angle)*0.32)*scale_factor
					size = Vector3(0.78,0.58+0.10*lobe,0.78)*scale_factor
				var basis = Basis(Vector3.UP,float(record.angle)).scaled(size)
				mm.set_instance_transform(index,Transform3D(basis,pos))
				mm.set_instance_color(index,Color.WHITE.lerp(record.color,0.12) if authored!=null else record.color)
				index += 1
		var batch = MultiMeshInstance3D.new()
		batch.name = kind.capitalize()
		batch.multimesh = mm
		batch.material_override = null if authored!=null else (shrub_material if kind=="shrubs" else foliage_material)
		batch.set_meta("imported",authored!=null)
		batch.set_meta("lobes",lobes)
		batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(batch)
		batches[kind] = batch
	# Use existing cover positions to avoid roads/entrances and new collision IDs.
	var grass: Array = layout.grass
	var litter = MultiMesh.new()
	litter.transform_format = MultiMesh.TRANSFORM_3D
	litter.mesh = shared_litter
	litter.instance_count = ceili(float(grass.size())/4.0)
	for i in range(litter.instance_count):
		var record: Dictionary = grass[i*4]
		var local: Vector2 = record.position-Vector2(cell)*Grid.CHUNK_SIZE
		var scale_value: float = clampf(float(record.scale),0.75,1.25)
		litter.set_instance_transform(i,Transform3D(Basis(Vector3.UP,float(record.angle)).scaled(Vector3.ONE*scale_value),Vector3(local.x,float(record.ground)+0.015,local.y)))
	var litter_batch = MultiMeshInstance3D.new()
	litter_batch.name = "GroundLitter"
	litter_batch.multimesh = litter
	litter_batch.material_override = litter_material
	litter_batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(litter_batch)
	batches["litter"] = litter_batch
	# Sparse authored accent plants: sample existing deterministic points.
	add_accent("wispy", "Grass_Wispy_Short",grass,12,0.90,cell)
	add_accent("ferns", "Fern_1",grass,18,0.90,cell)
	add_accent("rocks", "Rock_Medium_1",grass,24,0.92,cell)

func add_accent(key: String,asset: String,records: Array,stride: int,scale_value: float,cell: Vector2i) -> void:
	var mesh: ArrayMesh = Nature.mesh_for(asset)
	if mesh==null or records.is_empty(): return
	var mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = ceili(float(records.size())/stride)
	for i in range(mm.instance_count):
		var record: Dictionary = records[i*stride]
		var local: Vector2 = record.position-Vector2(cell)*Grid.CHUNK_SIZE
		var yaw: float = float(record.angle)+PI*0.5
		mm.set_instance_transform(i,Transform3D(Basis(Vector3.UP,yaw).scaled(Vector3.ONE*scale_value),Vector3(local.x,float(record.ground),local.y)))
	var batch = MultiMeshInstance3D.new()
	batch.name = key.capitalize()
	batch.multimesh = mm
	batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(batch)
	batches[key] = batch

func set_detail(tier: int,fraction: float = 1.0) -> void:
	for kind in batches:
		var batch: MultiMeshInstance3D = batches[kind]
		var count: int = batch.multimesh.instance_count
		var visible_count: int = count
		if tier==1:
			visible_count = 0 if kind in ["flowers","wispy","ferns"] else (count if kind=="shrubs" else ceili(count*(0.40 if batch.get_meta("imported",false) else 0.60)))
		elif tier>=2:
			visible_count = floori(float(count)*0.35) if kind=="shrubs" else 0
		visible_count = mini(count,ceili(visible_count*clampf(fraction,0.0,1.0)))
		if kind=="shrubs" and int(batch.get_meta("lobes",1))==3: visible_count = floori(float(visible_count)/3.0)*3
		batch.multimesh.visible_instance_count = visible_count
		batch.visible = visible_count>0
