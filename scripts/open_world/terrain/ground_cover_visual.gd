extends Node3D
## At most three MultiMesh draw batches per chunk. Small cover is non-solid.
const Grid = preload("res://scripts/open_world/core/chunk_coordinates.gd")
static var shared_grass: ArrayMesh
static var shared_flowers: ArrayMesh
static var shared_shrub: SphereMesh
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
	var count: int = 8 if not flowers else 3
	for i in range(count):
		var angle: float = float(i)*TAU/float(count)
		var across = Vector3(cos(angle),0,sin(angle))
		var outward = Vector3(-sin(angle),0,cos(angle))
		var center: Vector3 = outward*(0.045+0.018*i)
		var h: float = 0.26+0.045*float(posmod(i*3,7)) if not flowers else 0.40+0.04*i
		var wide: float = 0.035+0.007*float(i%3) if not flowers else 0.018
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
	shared_shrub = SphereMesh.new()
	shared_shrub.radial_segments = 7
	shared_shrub.rings = 3
	shrub_material = StandardMaterial3D.new()
	shrub_material.vertex_color_use_as_albedo = true
	shrub_material.roughness = 0.97

func setup(cell: Vector2i,layout: Dictionary) -> void:
	prepare()
	set_meta("ground_cover",true)
	for kind in ["grass","shrubs","flowers"]:
		var records: Array = layout[kind]
		var mesh: Mesh = shared_grass if kind=="grass" else (shared_shrub if kind=="shrubs" else shared_flowers)
		var mm = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = mesh
		var lobes: int = 3 if kind=="shrubs" else 1
		mm.instance_count = records.size()*lobes
		var index: int = 0
		for record in records:
			var local: Vector2 = record.position-Vector2(cell)*Grid.CHUNK_SIZE
			var scale_factor: float = record.scale
			for lobe in range(lobes):
				var pos = Vector3(local.x,float(record.ground)-0.08,local.y)
				var size = Vector3.ONE*scale_factor
				if kind=="shrubs":
					var angle: float = float(record.angle)+lobe*TAU/3.0
					pos += Vector3(cos(angle)*0.32,0.27+0.08*lobe,sin(angle)*0.32)*scale_factor
					size = Vector3(0.78,0.58+0.10*lobe,0.78)*scale_factor
				var basis = Basis(Vector3.UP,float(record.angle)).scaled(size)
				mm.set_instance_transform(index,Transform3D(basis,pos))
				mm.set_instance_color(index,record.color)
				index += 1
		var batch = MultiMeshInstance3D.new()
		batch.name = kind.capitalize()
		batch.multimesh = mm
		batch.material_override = shrub_material if kind=="shrubs" else foliage_material
		batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(batch)
		batches[kind] = batch

func set_detail(tier: int,fraction: float = 1.0) -> void:
	for kind in batches:
		var batch: MultiMeshInstance3D = batches[kind]
		var count: int = batch.multimesh.instance_count
		var visible_count: int = count
		if tier==1:
			visible_count = 0 if kind=="flowers" else (count if kind=="shrubs" else ceili(count*0.60))
		elif tier>=2:
			visible_count = floori(float(count)/6.0)*3 if kind=="shrubs" else 0
		visible_count = mini(count,ceili(visible_count*clampf(fraction,0.0,1.0)))
		if kind=="shrubs": visible_count = floori(float(visible_count)/3.0)*3
		batch.multimesh.visible_instance_count = visible_count
		batch.visible = visible_count>0
