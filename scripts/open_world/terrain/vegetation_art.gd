extends RefCounted
## Original faceted botanical kit. Grounded meshes in metres, shared by chunks.
static var cache: Dictionary = {}
static var material: StandardMaterial3D

static func face(st: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,tint: Color,hint: Vector3) -> void:
	var n: Vector3 = (c-a).cross(b-a)
	if n.length_squared()<0.000000001: return
	if n.dot(hint)<0.0:
		var tmp: Vector3 = b
		b = c
		c = tmp
		n = -n
	for p in [a,b,c]:
		st.set_normal(n.normalized())
		st.set_color(tint)
		st.add_vertex(p)

static func foliage(st: SurfaceTool,center: Vector3,size: Vector3,rng: RandomNumberGenerator,tint: Color) -> void:
	# Individual irregular canopy masses with hard geometric planes.
	var ball := SphereMesh.new()
	ball.radial_segments = 9
	ball.rings = 5
	var arrays: Array = ball.get_mesh_arrays()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var phase: float = rng.randf_range(0,TAU)
	for i in range(verts.size()):
		var p: Vector3 = verts[i]*2.0
		var bump: float = 1.0+0.13*sin(p.x*9.0+p.y*4.0+phase)*cos(p.z*7.0-phase)
		verts[i] = center+p*size*0.5*bump
	for i in range(0,indices.size(),3):
		var a: Vector3 = verts[indices[i]]
		var b: Vector3 = verts[indices[i+1]]
		var c: Vector3 = verts[indices[i+2]]
		var normal: Vector3 = (a+b+c)/3.0-center
		var tone: float = clampf(0.83+normal.normalized().y*0.15+rng.randf_range(-0.075,0.075),0.62,1.12)
		face(st,a,b,c,tint*tone,normal)

static func branch(st: SurfaceTool,a: Vector3,b: Vector3,r0: float,r1: float,tint: Color) -> void:
	var axis: Vector3 = (b-a).normalized()
	var right: Vector3 = axis.cross(Vector3.FORWARD).normalized()
	if right.length_squared()<0.1: right = Vector3.RIGHT
	var forward: Vector3 = axis.cross(right).normalized()
	for i in range(7):
		var u: Vector3 = right*cos(i*TAU/7.0)+forward*sin(i*TAU/7.0)
		var v: Vector3 = right*cos((i+1)*TAU/7.0)+forward*sin((i+1)*TAU/7.0)
		var color: Color = tint*(0.80+0.045*i)
		face(st,a+u*r0,a+v*r0,b+v*r1,color,u+v)
		face(st,a+u*r0,b+v*r1,b+u*r1,color,u+v)

static func blade(st: SurfaceTool,base: Vector3,direction: Vector3,h: float,w: float,tint: Color) -> void:
	var side := Vector3(-direction.z,0,direction.x)*w
	var mid: Vector3 = base+Vector3.UP*h*0.52+direction*h*0.11
	var tip: Vector3 = base+Vector3.UP*h+direction*h*0.33
	var ridge: Vector3 = mid+direction*w*0.48
	var root: Vector3 = base+direction*w*0.24
	# Folded blade, not a flat billboard. Dark roots and sunlit tips.
	for sign_value in [-1.0,1.0]:
		var edge: Vector3 = side*sign_value
		var tone: Color = tint*(0.82 if sign_value<0 else 1.03)
		face(st,base+edge,root,ridge,tone.darkened(0.20),direction)
		face(st,base+edge,ridge,mid+edge*0.67,tone,direction)
		face(st,mid+edge*0.67,ridge,tip,tone.lightened(0.10),direction)

static func mesh_for(kind: String) -> ArrayMesh:
	if cache.has(kind): return cache[kind]
	if material==null:
		material = StandardMaterial3D.new()
		material.vertex_color_use_as_albedo = true
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		material.roughness = 0.95
		material.metallic_specular = 0.12
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(material)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(kind)
	if kind=="grass":
		for i in range(14):
			var angle: float = rng.randf_range(0,TAU)
			var dir := Vector3(cos(angle),0,sin(angle))
			var base: Vector3 = dir*rng.randf_range(0.035,0.38)
			var tint: Color = [Color("#536337"),Color("#697449"),Color("#3d512d"),Color("#897e50")][i%4]
			blade(st,base,dir,rng.randf_range(0.38,0.80),rng.randf_range(0.065,0.105),tint)
	elif kind=="shrub":
		for i in range(7):
			var angle: float = i*TAU/6.0+rng.randf_range(-0.2,0.2)
			var radius: float = 0.0 if i==6 else rng.randf_range(0.27,0.46)
			var center := Vector3(cos(angle)*radius,0.43+(0.20 if i==6 else rng.randf_range(-0.09,0.08)),sin(angle)*radius)
			foliage(st,center,Vector3(0.74,0.75,0.72)*rng.randf_range(0.85,1.12),rng,Color("#4f613b"))
	else:
		# A 1m reference-height tree: forks and multiple overlapping crowns.
		var bark := Color("#72604a")
		var trunk := Vector3(0.035,0.58,-0.018)
		branch(st,Vector3.ZERO,trunk,0.049,0.022,bark)
		var tint := Color("#425d38") if kind=="tree" else Color("#53653c")
		for i in range(7):
			var angle: float = i*TAU/6.0+rng.randf_range(-0.18,0.18)
			var distance: float = 0.0 if i==6 else rng.randf_range(0.14,0.23)
			var center := Vector3(cos(angle)*distance,0.73+(0.10 if i==6 else rng.randf_range(-0.065,0.035)),sin(angle)*distance)
			branch(st,Vector3(0.02,0.35+0.025*(i%3),0),center,0.024,0.009,bark)
			foliage(st,center,Vector3(0.50,0.40,0.47)*rng.randf_range(0.87,1.12),rng,tint)
	var mesh: ArrayMesh = st.commit()
	cache[kind] = mesh
	return mesh
