extends RefCounted
## Original full vehicle meshes in metres, local +Z is front. Body, windows,
## wheel wells and axles use a single dimensional contract, not scaled cubes.
## Each model is cached; a second mesh contains only near-range trim.
const Photo = preload("res://scripts/open_world/terrain/photographic_surfaces.gd")
const SIZES := {"sports":Vector3(1.9,1.45,4.55),"pickup":Vector3(2.0,1.85,4.85),"truck":Vector3(2.4,2.8,6.2)}
const PAINTS: Array[Color] = [Color("#777c72"),Color("#52666a"),Color("#806452"),Color("#a39a87")]
const COLORS := {"glass":Color("#344449"),"rubber":Color("#272b29"),"rim":Color("#858981"),"dark":Color("#343833"),"trim":Color("#646b66"),"head":Color("#c8c5a8"),"tail":Color("#86423a"),"rust":Color("#765743"),"bed":Color("#5a6059")}
static var models: Dictionary = {}
static var materials: Dictionary = {}

static func material(key: String,variant: int) -> Material:
	var cache_key: Array = [key,variant if key=="body" else 0]
	if materials.has(cache_key): return materials[cache_key]
	if key=="body":
		var tex: Texture2D = Photo.architecture_texture("metal","albedo")
		if tex!=null:
			var finish := ShaderMaterial.new()
			finish.shader = preload("res://shaders/wreck_paint.gdshader")
			finish.set_shader_parameter("paint",PAINTS[posmod(variant,PAINTS.size())])
			finish.set_shader_parameter("metal_map",tex)
			finish.set_shader_parameter("wear_seed",float(variant))
			materials[cache_key] = finish
			return finish
	var value := StandardMaterial3D.new()
	value.albedo_color = PAINTS[posmod(variant,PAINTS.size())] if key=="body" else COLORS[key]
	value.roughness = 0.72 if key=="body" else (0.32 if key=="glass" else 0.91)
	value.metallic = 0.32 if key in ["rim","trim","body"] else 0.0
	value.metallic_specular = 0.30 if key=="glass" else 0.18
	value.cull_mode = BaseMaterial3D.CULL_DISABLED
	if key in ["body","bed","rust","trim"]:
		var tex: Texture2D = Photo.architecture_texture("metal","normal")
		if tex!=null:
			value.normal_enabled = true
			value.normal_texture = tex
			value.normal_scale = 0.19
			value.uv1_triplanar = true
			value.uv1_scale = Vector3.ONE*2.0
	materials[cache_key] = value
	return value

static func surface(g: Dictionary,key: String) -> SurfaceTool:
	if not g.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		g[key] = st
	return g[key]

static func quad(g: Dictionary,key: String,a: Vector3,b: Vector3,c: Vector3,d: Vector3) -> void:
	var st: SurfaceTool = surface(g,key)
	var n: Vector3 = (c-a).cross(b-a).normalized()
	if n.length_squared()<0.001: return
	var vertices: Array[Vector3] = [a,b,c]
	if not c.is_equal_approx(d): vertices.append_array([a,c,d])
	for p in vertices:
		st.set_normal(n)
		st.set_uv(Vector2(p.x+p.z,p.y))
		st.add_vertex(p)

static func box(g: Dictionary,key: String,at: Vector3,size: Vector3) -> void:
	var m := BoxMesh.new()
	m.size = size
	surface(g,key).append_from(m,0,Transform3D(Basis.IDENTITY,at))

static func cylinder(g: Dictionary,key: String,at: Vector3,radius: float,width: float,segments: int = 24) -> void:
	var m := CylinderMesh.new()
	m.top_radius = radius
	m.bottom_radius = radius
	m.height = width
	m.radial_segments = segments
	m.rings = 1
	surface(g,key).append_from(m,0,Transform3D(Basis(Vector3.FORWARD,PI*0.5),at))

static func ring(z: float,half_width: float,low: float,high: float) -> Array[Vector3]:
	var bevel: float = minf(0.12,(high-low)*0.38)
	var base_bevel: float = minf(0.07,(high-low)*0.30)
	return [Vector3(-half_width*0.82,low,z),Vector3(-half_width,low+base_bevel,z),Vector3(-half_width,high-bevel,z),Vector3(-half_width*0.81,high,z),Vector3(half_width*0.81,high,z),Vector3(half_width,high-bevel,z),Vector3(half_width,low+base_bevel,z),Vector3(half_width*0.82,low,z)]

static func loft(g: Dictionary,key: String,rings: Array) -> void:
	for i in range(rings.size()-1):
		var a: Array = rings[i]
		var b: Array = rings[i+1]
		for j in range(a.size()):
			var k: int = (j+1)%a.size()
			quad(g,key,a[j],a[k],b[k],b[j])
	for idx in [0,rings.size()-1]:
		var points: Array = rings[idx]
		for j in range(1,points.size()-1):
			quad(g,key,points[0],points[j],points[j+1],points[j+1])

static func make_body(g: Dictionary,size: Vector3,kind: String) -> void:
	var w: float = size.x*0.5
	var l: float = size.z*0.5
	var radius: float = 0.34 if kind=="sports" else (0.40 if kind=="pickup" else 0.47)
	var axle: float = l*0.60
	var low: float = radius*0.85
	var high: float = size.y*(0.60 if kind=="sports" else (0.55 if kind=="pickup" else 0.44))
	var rings: Array = []
	for i in range(41):
		var z: float = lerpf(-l+0.035,l-0.035,float(i)/40.0)
		var f: float = absf(z)/l
		var half: float = w*(0.98-0.10*pow(f,7))
		var arch: float = absf(absf(z)-axle)
		var arch_bottom: float = low
		if arch<radius+0.06:
			arch_bottom = maxf(low,radius+sqrt(maxf(0.0,pow(radius+0.06,2)-arch*arch)))
		var top: float = high-0.10*pow(f,5)
		arch_bottom = minf(arch_bottom,top-0.16)
		rings.append(ring(z,half,arch_bottom,top))
	loft(g,"body",rings)
	# Separate dark chassis under the wheel arches.
	box(g,"dark",Vector3(0,low+0.04,0),Vector3(w*1.24,0.14,size.z*0.78))
	for z in [-axle,axle]:
		cylinder(g,"dark",Vector3(0,radius,z),0.065,size.x*0.82,12)
		for s in [-1.0,1.0]:
			var x: float = s*(w-0.12)
			cylinder(g,"rubber",Vector3(x,radius,z),radius,0.24 if kind!="truck" else 0.26,32)
			cylinder(g,"rim",Vector3(s*(w-0.012),radius,z),radius*0.60,0.025,24)
			cylinder(g,"dark",Vector3(s*(w-0.002),radius,z),radius*0.41,0.016,24)
			cylinder(g,"rim",Vector3(s*(w-0.004),radius,z),radius*0.18,0.022,16)
			for i in range(6):
				var angle: float = TAU*float(i)/6.0
				cylinder(g,"rim",Vector3(s*(w-0.006),radius+cos(angle)*radius*0.30,z+sin(angle)*radius*0.30),radius*0.055,0.018,10)
	var front: float = l-0.015
	var back: float = -l+0.015
	for z in [front,back]:
		box(g,"trim",Vector3(0,low+0.08,z),Vector3(w*1.74,0.18,0.03))
		for s in [-1.0,1.0]:
			box(g,"dark",Vector3(s*w*0.66,high-0.16,z),Vector3(w*0.52,0.23,0.035))
			box(g,"head" if z>0.0 else "tail",Vector3(s*w*0.66,high-0.16,z+signf(z)*0.018),Vector3(w*0.44,0.15,0.02))
	box(g,"dark",Vector3(0,high-0.18,front),Vector3(w*0.77,0.25,0.04))
	for i in range(5):
		box(g,"trim",Vector3(0,high-0.28+float(i)*0.045,front+0.024),Vector3(w*0.70,0.014,0.016))
	box(g,"head",Vector3(0,low+0.15,back-0.02),Vector3(0.31,0.13,0.018))
	# Body cabin has sloping glass and a separate roof with proper pillars.
	var rear: float = -l*0.48 if kind=="sports" else (-l*0.08 if kind=="pickup" else l*0.12)
	var nose: float = l*0.46 if kind=="sports" else l*0.65
	var rear_top: float = rear+0.23
	var front_top: float = nose-0.30
	var roof: float = size.y-0.035
	var bottom: float = high-0.015
	var bw: float = w*0.82
	var tw: float = w*0.68
	if kind=="truck":
		roof = size.y*0.85
		bw = w*0.88
		tw = w*0.83
	for s in [-1.0,1.0]:
		var a := Vector3(s*bw,bottom,rear)
		var b := Vector3(s*bw,bottom,nose)
		var c := Vector3(s*tw,roof-0.06,front_top)
		var d := Vector3(s*tw,roof-0.06,rear_top)
		quad(g,"glass",a,b,c,d)
		var split: float = lerpf(rear,nose,0.48)
		var top_split: float = lerpf(rear_top,front_top,0.48)
		quad(g,"dark",Vector3(s*bw,bottom,split-0.043),Vector3(s*bw,bottom,split+0.043),Vector3(s*tw,roof-0.06,top_split+0.043),Vector3(s*tw,roof-0.06,top_split-0.043))
		quad(g,"body",a,a+Vector3(0,0,0.055),d+Vector3(0,0,0.055),d)
		quad(g,"body",b-Vector3(0,0,0.055),b,c,c-Vector3(0,0,0.055))
	quad(g,"glass",Vector3(-bw,bottom,nose),Vector3(bw,bottom,nose),Vector3(tw,roof-0.06,front_top),Vector3(-tw,roof-0.06,front_top))
	quad(g,"glass",Vector3(bw,bottom,rear),Vector3(-bw,bottom,rear),Vector3(-tw,roof-0.06,rear_top),Vector3(tw,roof-0.06,rear_top))
	loft(g,"body",[ring(rear_top-0.025,tw,roof-0.08,roof),ring(front_top+0.025,tw,roof-0.08,roof)])
	if kind=="pickup":
		var bed_len: float = rear+l-0.14
		var bed_z: float = -l+0.08+bed_len*0.5
		box(g,"bed",Vector3(0,high+0.015,bed_z),Vector3(w*1.54,0.04,bed_len))
		for s in [-1.0,1.0]:
			box(g,"body",Vector3(s*w*0.86,high+0.14,bed_z),Vector3(w*0.22,0.28,bed_len))
		box(g,"body",Vector3(0,high+0.14,-l+0.08),Vector3(w*1.72,0.28,0.10))
	elif kind=="truck":
		var cargo_len: float = rear+l-0.16
		var cargo_z: float = -l+0.07+cargo_len*0.5
		var cargo_h: float = size.y-high-0.05
		box(g,"bed",Vector3(0,high+cargo_h*0.5,cargo_z),Vector3(w*1.88,cargo_h,cargo_len))
		for s in [-1.0,1.0]:
			for i in range(7):
				box(g,"trim",Vector3(s*w*0.945,high+cargo_h*(float(i)+0.5)/7.0,cargo_z),Vector3(0.025,0.025,cargo_len-0.06))

static func trim(g: Dictionary,size: Vector3,kind: String,variant: int) -> void:
	var w: float = size.x*0.5
	var l: float = size.z*0.5
	var high: float = size.y*(0.60 if kind=="sports" else (0.55 if kind=="pickup" else 0.44))
	for s in [-1.0,1.0]:
		for z in ([0.15,-0.75] if kind=="sports" else [l*0.20]):
			box(g,"dark",Vector3(s*(w-0.008),high-0.24,z),Vector3(0.02,0.045,0.20))
			box(g,"trim",Vector3(s*w,high-0.23,z),Vector3(0.025,0.025,0.13))
		box(g,"trim",Vector3(s*(w-0.012),high-0.19,l*0.40),Vector3(0.025,0.045,0.24))
		for i in range(4):
			if variant>=2: box(g,"rust",Vector3(s*(w-0.025),high-0.30,-l*0.23+float(i)*0.12),Vector3(0.018,0.024,0.09))
	# Door shut lines and mirrors, inside the declared width envelope.
	for side in [-1.0,1.0]:
		var x: float = side*(w-0.012)
		var door_z: float = l*0.13
		box(g,"dark",Vector3(x,high-0.18,door_z-0.48),Vector3(0.018,0.35,0.024))
		box(g,"dark",Vector3(x,high-0.18,door_z+0.51),Vector3(0.018,0.35,0.024))
		box(g,"dark",Vector3(x,high-0.35,door_z),Vector3(0.018,0.025,0.99))
		box(g,"dark",Vector3(side*w*0.91,high+0.10,l*0.43),Vector3(w*0.16,0.11,0.19))
		box(g,"rim",Vector3(side*w*0.91,high+0.10,l*0.43-0.10),Vector3(w*0.12,0.075,0.018))
	if kind=="pickup":
		for i in range(7):
			box(g,"trim",Vector3((float(i)-3)*w*0.19,high+0.045,-l*0.55),Vector3(0.025,0.02,l*0.73))

static func commit(g: Dictionary,variant: int) -> ArrayMesh:
	var result := ArrayMesh.new()
	for key in g:
		var st: SurfaceTool = g[key]
		st.set_material(material(key,variant))
		st.commit(result)
	return result

static func model(kind: String,variant: int) -> Dictionary:
	var key: Array = [kind,posmod(variant,4)]
	if models.has(key): return models[key]
	var size: Vector3 = SIZES[kind]
	var body: Dictionary = {}
	var details: Dictionary = {}
	make_body(body,size,kind)
	trim(details,size,kind,variant)
	var result: Dictionary = {"body":commit(body,variant),"details":commit(details,variant),"size":size}
	models[key] = result
	return result

static func fit(parent: Node3D,kind: String,size: Vector3,variant: int) -> Dictionary:
	var data: Dictionary = model(kind,variant)
	var bounds: AABB = data.body.get_aabb().merge(data.details.get_aabb())
	var scale_factor: Vector3 = size/bounds.size
	var main := MeshInstance3D.new()
	main.mesh = data.body
	main.scale = scale_factor
	main.position = -Vector3(bounds.get_center().x,bounds.position.y,bounds.get_center().z)*scale_factor
	parent.add_child(main)
	var details := MeshInstance3D.new()
	details.mesh = data.details
	details.scale = main.scale
	details.position = main.position
	parent.add_child(details)
	return {"body":main,"details":details}
