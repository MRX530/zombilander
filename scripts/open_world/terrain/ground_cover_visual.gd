extends Node3D
## Original volumetric foliage, imported accent plants and bounded MultiMeshes.
const Grass = preload("res://scripts/open_world/terrain/natural_grass.gd")
const Art = preload("res://scripts/open_world/terrain/vegetation_art.gd")
const Grid = preload("res://scripts/open_world/core/chunk_coordinates.gd")
static var shared_grass: ArrayMesh
static var shared_flowers: ArrayMesh
static var shared_shrub: ArrayMesh
static var shared_litter: ArrayMesh
static var litter_material: StandardMaterial3D
const Scene14 = preload("res://scripts/open_world/terrain/scene14_assets.gd")
const Nature = preload("res://scripts/open_world/terrain/nature_assets.gd")
static var foliage_material: ShaderMaterial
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
	shared_grass = Grass.surface(true)
	shared_flowers = make_tuft(true)
	foliage_material = ShaderMaterial.new()
	foliage_material.shader = preload("res://shaders/open_world_ground_cover.gdshader")
	shared_shrub = Art.mesh_for("shrub")
	shared_litter = make_litter()
	litter_material = StandardMaterial3D.new()
	litter_material.vertex_color_use_as_albedo = true
	litter_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	litter_material.roughness = 1.0

## One small shared mesh: irregular angular stones, dry leaf shapes and a twig.
static func make_litter() -> ArrayMesh:
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng = RandomNumberGenerator.new()
	rng.seed = 19562
	# Compact irregular weathered pebbles, anchored within a 0.3m footprint.
	for i in range(3):
		var c := Vector3(rng.randf_range(-0.15,0.15),-0.012,rng.randf_range(-0.15,0.15))
		var radius: float = rng.randf_range(0.038,0.10)
		var ring: Array[Vector3] = []
		for j in range(9):
			var a: float = j*TAU/9.0
			ring.append(Vector3(cos(a)*radius*rng.randf_range(0.75,1.20),0,sin(a)*radius*rng.randf_range(0.75,1.20)))
		for j in range(9):
			var a: Vector3 = ring[j]
			var b: Vector3 = ring[(j+1)%9]
			var m: Vector3 = a*0.84+Vector3.UP*radius*0.35
			var n: Vector3 = b*0.84+Vector3.UP*radius*0.35
			var top: Vector3 = c+Vector3(0.015,radius*0.62,-0.009)
			var tint: Color = Color("#858274").lerp(Color("#615e53"),rng.randf()*0.55)
			triangle(st,c+a,c+b,c+n,tint,tint)
			triangle(st,c+a,c+n,c+m,tint,tint.lightened(0.04))
			triangle(st,c+m,c+n,top,tint,tint.lightened(0.08))
	for i in range(9):
		var c := Vector3(rng.randf_range(-0.18,0.18),0.0,rng.randf_range(-0.18,0.18))
		var d := Vector3(cos(i*2.39),0,sin(i*2.39))*rng.randf_range(0.025,0.055)
		var side := Vector3(-d.z,0,d.x)*0.42
		var tint: Color = [Color("#92754b"),Color("#b69b64"),Color("#62563c")][i%3]
		triangle(st,c-d,c+side,c+d,tint,tint.lightened(0.08))
		triangle(st,c-d,c+d,c-side,tint,tint.darkened(0.12))
	st.generate_normals()
	return st.commit()

func setup(cell: Vector2i,layout: Dictionary) -> void:
	prepare()
	Nature.prepare()
	set_meta("ground_cover",true)
	set_meta("imported_nature",Nature.complete())
	var pilot_bananas: bool=false
	for record in layout.shrubs:
		if record.get("pilot_banana",false): pilot_bananas=true; break
	for kind in ["grass","shrubs","shrubs1","shrubs2","flowers"]:
		var records: Array = []
		var mesh: Mesh
		var banana_batch: bool=pilot_bananas and kind=="shrubs2"
		if kind.begins_with("shrubs"):
			var variant: int = 0 if kind=="shrubs" else int(kind.right(1))
			for record in layout.shrubs:
				var slot: int=2 if record.get("pilot_banana",false) else posmod(hash(record.position),2 if pilot_bananas else 3)
				if slot==variant: records.append(record)
			mesh = Art.mesh_for("banana" if banana_batch else ("shrub" if variant==0 else "shrub"+str(variant)))
		else:
			records = layout[kind]
			mesh = shared_grass if kind=="grass" else shared_flowers
		var mm = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = kind=="grass"
		mm.mesh = mesh
		mm.instance_count = records.size()
		for i in range(records.size()):
			var record: Dictionary = records[i]
			var local: Vector2 = record.position-Vector2(cell)*Grid.CHUNK_SIZE
			var size: Vector3 = Vector3.ONE*float(record.scale)
			if kind=="grass":
				var spread: float = clampf(float(record.scale),0.24,1.10)
				size = Vector3(spread,clampf(float(record.scale),0.24,1.12)*float(record.get("height_scale",0.55 if record.get("roadside",false) else 0.85)),spread)
				mm.set_instance_custom_data(i,Color((float(record.get("species",0))+0.5)/3.0,float(record.get("variation",fposmod(float(record.angle),1.0))),0.0,1.0))
			if banana_batch: size *= 0.88
			var pos := Vector3(local.x,float(record.ground)-(0.015 if kind=="grass" else 0.08),local.y)
			var cover_basis: Basis = Basis(Vector3.UP,float(record.angle))*Basis.from_scale(size)
			mm.set_instance_transform(i,Transform3D(cover_basis,pos))
			mm.set_instance_color(i,Color.WHITE.lerp(record.color,0.16 if kind=="grass" else 0.16) if kind!="flowers" else record.color)
		var batch = MultiMeshInstance3D.new()
		batch.name = kind.capitalize()
		batch.multimesh = mm
		batch.material_override = Grass.grass_material() if kind=="grass" else (foliage_material if kind=="flowers" else null)
		batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if kind.begins_with("shrubs") else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(batch)
		batches[kind] = batch
	# Use existing cover positions to avoid roads/entrances and new collision IDs.
	var grass: Array = layout.grass
	var litter = MultiMesh.new()
	litter.transform_format = MultiMesh.TRANSFORM_3D
	litter.mesh = shared_litter
	litter.instance_count = ceili(float(grass.size())/60.0)
	for i in range(litter.instance_count):
		var record: Dictionary = grass[i*60]
		var local: Vector2 = record.position-Vector2(cell)*Grid.CHUNK_SIZE
		var scale_value: float = clampf(float(record.scale),0.75,1.25)
		var normal: Vector3 = record.get("litter_normal",Vector3.UP)
		var align := Basis(Quaternion(Vector3.UP,normal))
		var cover_basis: Basis = align*Basis(Vector3.UP,float(record.angle))*Basis.from_scale(Vector3.ONE*scale_value)
		litter.set_instance_transform(i,Transform3D(cover_basis,Vector3(local.x,float(record.ground)-0.014,local.y)))
	var litter_batch = MultiMeshInstance3D.new()
	litter_batch.name = "GroundLitter"
	litter_batch.multimesh = litter
	litter_batch.material_override = litter_material
	litter_batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(litter_batch)
	batches["litter"] = litter_batch
	# Sparse authored accent plants: sample existing deterministic points.
	add_accent("ferns", "Fern_1",grass,180,0.66,cell)

func add_accent(key: String,asset: String,records: Array,stride: int,scale_value: float,cell: Vector2i) -> void:
	var mesh: ArrayMesh = Scene14.mesh_for("fern_02") if asset=="Fern_1" else null
	if mesh==null: mesh = Nature.mesh_for(asset)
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
	if asset=="Fern_1" and mesh==Scene14.mesh_for("fern_02"): batch.set_meta("scene14_asset","fern_02")
	batch.multimesh = mm
	batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(batch)
	batches[key] = batch

func set_detail(tier: int,fraction: float = 1.0) -> void:
	for kind in batches:
		var batch: MultiMeshInstance3D = batches[kind]
		if kind=="grass":
			var mesh: Mesh = Grass.surface(tier==0 and fraction>=0.95)
			if batch.multimesh.mesh!=mesh: batch.multimesh.mesh = mesh
		var count: int = batch.multimesh.instance_count
		var visible_count: int = count
		if tier==1:
			visible_count = 0 if kind in ["flowers","wispy","ferns"] else (count if kind.begins_with("shrubs") else ceili(count*0.60))
		elif tier>=2:
			visible_count = floori(float(count)*0.35) if kind.begins_with("shrubs") else 0
		visible_count = mini(count,ceili(visible_count*clampf(fraction,0.0,1.0)))
		batch.multimesh.visible_instance_count = visible_count
		batch.visible = visible_count>0
		batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if tier==0 and kind.begins_with("shrubs") and fraction>=0.95 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
