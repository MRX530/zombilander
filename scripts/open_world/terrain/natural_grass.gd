extends RefCounted
## Metre-scale patch of fine curved blades. Stable footprint at both LODs.
## No broad folded leaves, individual scene nodes, or alpha overdraw.
const NEAR_BLADES: int = 48
const MID_BLADES: int = 16
static var meshes: Dictionary = {}
static var material: ShaderMaterial

static func surface(near: bool) -> ArrayMesh:
	if meshes.has(near): return meshes[near]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 41967
	for i in range(NEAR_BLADES):
		var azimuth: float = rng.randf_range(0.0,TAU)
		var dir := Vector3(cos(azimuth),0,sin(azimuth))
		var across := Vector3(-dir.z,0,dir.x)
		# Six loose micro-clumps with interspersed solitary blades. Arching
		# leaves create uneven silhouettes without looking like agave plants.
		var group: int = i%6
		var center_angle: float = float(group)*TAU/6.0+0.37
		var center_radius: float = 0.0 if group==0 else 0.31
		var angle: float = rng.randf_range(0.0,TAU)
		var radius: float = sqrt(rng.randf())*0.17
		var root := Vector3(cos(center_angle)*center_radius+cos(angle)*radius,0,sin(center_angle)*center_radius+sin(angle)*radius)
		var h: float = rng.randf_range(0.12,0.32)*(1.0-root.length()*0.30)
		var width: float = rng.randf_range(0.013,0.023)
		var bend: float = rng.randf_range(0.045,0.155)
		var tint: Color = Color("#829451").lerp(Color("#b2b47c"),rng.randf()*0.65)
		if i%9==0: tint = Color("#a79a67")
		var middle: Vector3 = root+Vector3.UP*h*0.70+dir*bend*0.28
		var tip: Vector3 = root+Vector3.UP*h*rng.randf_range(0.79,0.99)+dir*bend
		if not near and i%3!=0: continue
		var normal: Vector3 = (Vector3.UP*0.82-dir*0.38).normalized()
		var base: Color = tint.darkened(0.14)
		if near:
			tri(st,root-across*width,root+across*width,middle+across*width*0.64,base,base,tint,normal)
			tri(st,root-across*width,middle+across*width*0.64,middle-across*width*0.64,base,tint,tint,normal)
			tri(st,middle-across*width*0.64,middle+across*width*0.64,tip,tint,tint,tint.lightened(0.12),normal)
		else:
			tri(st,root-across*width*1.35,root+across*width*1.35,tip,base,base,tint,normal)
	var mesh: ArrayMesh = st.commit()
	meshes[near] = mesh
	return mesh

static func tri(st: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,ca: Color,cb: Color,cc: Color,normal: Vector3) -> void:
	var points := [a,b,c]
	var colors := [ca,cb,cc]
	for i in range(3):
		st.set_normal(normal)
		st.set_color(colors[i])
		st.add_vertex(points[i])

static func grass_material() -> ShaderMaterial:
	if material==null:
		material = ShaderMaterial.new()
		material.shader = preload("res://shaders/natural_grass.gdshader")
	return material
