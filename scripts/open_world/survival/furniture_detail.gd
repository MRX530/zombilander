extends RefCounted
## Original detailed furniture meshes. Normalized dimensions, real geometry
## (rounded cushions, joinery, drawers, legs, handles, burners and shelves).
## Meshes are shared; collision envelopes are owned by InteriorRoom.
const Photo = preload("res://scripts/open_world/terrain/photographic_surfaces.gd")
const KEYS: Array[String] = ["bedSingle","bookcaseOpen","bookcaseClosedDoors","kitchenFridge","kitchenCabinet","kitchenSink","kitchenStove","loungeSofa","tableCoffee","table","chair","desk","chairDesk","cardboardBoxClosed","cardboardBoxOpen","cabinetBedDrawer","bathroomCabinet"]
const TINTS := {"wood":Color("#77604b"),"edge":Color("#4d4035"),"cloth":Color("#8d8671"),"upholstery":Color("#68634d"),"linen":Color("#b1a998"),"metal":Color("#737c78"),"dark":Color("#343a37"),"paint":Color("#aaa99b"),"paper":Color("#927c55")}
static var cache: Dictionary = {}
static var mats: Dictionary = {}
static var cubes: Dictionary = {}
static var fabric_normal: ImageTexture

static func material(key: String) -> Material:
	if mats.has(key): return mats[key]
	var tint: Color = TINTS[key]
	var tex: String = {"wood":"wood_planks","edge":"wood_planks","metal":"metal","paint":"plaster_worn"}.get(key,"")
	var value: StandardMaterial3D = Photo.architecture(tex,tint,0.9) if tex!="" else null
	if value==null:
		value = StandardMaterial3D.new()
		value.albedo_color = tint
		value.roughness = 0.96
		if key in ["cloth","linen","upholstery"]:
			value.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
			value.roughness = 1.0
			value.metallic_specular = 0.08
			value.normal_enabled = true
			value.normal_texture = weave()
			value.normal_scale = 0.25 if key=="upholstery" else 0.16
			value.uv1_triplanar = true
			value.uv1_world_triplanar = true
			value.uv1_scale = Vector3.ONE*8.0
			value.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mats[key] = value
	return value

static func weave() -> ImageTexture:
	if fabric_normal!=null: return fabric_normal
	var img := Image.create(64,64,false,Image.FORMAT_RGB8)
	for y in range(64):
		for x in range(64):
			var a: float = sin(float(x)*TAU/8.0)*0.20
			var b: float = sin(float(y)*TAU/8.0)*0.20
			var n := Vector3(a,b,1.0).normalized()
			img.set_pixel(x,y,Color(n.x*0.5+0.5,n.y*0.5+0.5,n.z*0.5+0.5))
	img.generate_mipmaps(true)
	fabric_normal = ImageTexture.create_from_image(img)
	return fabric_normal

# Rounded cuboid tessellation: separate face vertices preserve continuous
# outward normals across bevels. Four edge samples per axis avoid sharp boxes.
static func rounded(size: Vector3,bevel: float) -> ArrayMesh:
	var r: float = minf(bevel,minf(size.x,minf(size.y,size.z))*0.45)
	var key: Array = [size,r]
	if cubes.has(key): return cubes[key]
	var half: Vector3 = size*0.5
	var inner: Vector3 = half-Vector3.ONE*r
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for axis in range(3):
		var u: int = (axis+1)%3
		var v: int = (axis+2)%3
		for sign_value in [-1.0,1.0]:
			var us: Array[float] = [-half[u],-inner[u]-r*0.5,-inner[u],inner[u],inner[u]+r*0.5,half[u]]
			var vs: Array[float] = [-half[v],-inner[v]-r*0.5,-inner[v],inner[v],inner[v]+r*0.5,half[v]]
			for i in range(5):
				for j in range(5):
					var points: Array[Vector2] = [Vector2(us[i],vs[j]),Vector2(us[i+1],vs[j]),Vector2(us[i+1],vs[j+1]),Vector2(us[i],vs[j+1])]
					# Godot uses clockwise front faces.
					var order: Array = [0,2,1,0,3,2] if sign_value>0.0 else [0,1,2,0,2,3]
					for index in order:
						var point := Vector3.ZERO
						point[axis] = sign_value*half[axis]
						point[u] = points[index].x
						point[v] = points[index].y
						var center := point.clamp(-inner,inner)
						var normal := (point-center).normalized()
						st.set_normal(normal)
						st.set_uv(Vector2(points[index].x/size[u]+0.5,points[index].y/size[v]+0.5))
						st.add_vertex(center+normal*r)
	st.index()
	var mesh := st.commit()
	cubes[key] = mesh
	return mesh

static func part(groups: Dictionary,key: String,at: Vector3,size: Vector3,bevel: float = 0.012) -> void:
	if not groups.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		groups[key] = st
	groups[key].append_from(rounded(size,bevel),0,Transform3D(Basis.IDENTITY,at))

static func cylinder(groups: Dictionary,key: String,at: Vector3,radius: float,height: float,axis: Vector3 = Vector3.UP) -> void:
	if not groups.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		groups[key] = st
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 14
	mesh.rings = 1
	var basis := Basis.IDENTITY if axis==Vector3.UP else Basis(Vector3.RIGHT,PI*0.5)
	groups[key].append_from(mesh,0,Transform3D(basis,at))

static func legs(g: Dictionary,y: float,height: float,spread: float = 0.36) -> void:
	for x in [-spread,spread]:
		for z in [-0.36,0.36]:
			part(g,"wood",Vector3(x,y,z),Vector3(0.085,height,0.085),0.012)

static func handle(g: Dictionary,x: float,y: float,z: float,width: float = 0.18) -> void:
	for s in [-1.0,1.0]: part(g,"metal",Vector3(x+s*width*0.5,y,z),Vector3(0.025,0.025,0.035),0.004)
	part(g,"metal",Vector3(x,y,z+0.02),Vector3(width+0.025,0.026,0.027),0.008)

static func model(key: String) -> ArrayMesh:
	if not KEYS.has(key): return null
	if cache.has(key): return cache[key]
	var g: Dictionary = {}
	match key:
		"bedSingle":
			legs(g,-0.39,0.22)
			part(g,"wood",Vector3(0,-0.20,0),Vector3(1.0,0.20,1.0),0.035)
			part(g,"linen",Vector3(0,0.02,0),Vector3(0.94,0.24,0.93),0.07)
			part(g,"cloth",Vector3(0,0.15,0.13),Vector3(0.91,0.09,0.64),0.038)
			for i in range(4): part(g,"linen",Vector3(0,0.202,0.04+float(i)*0.095),Vector3(0.82,0.012,0.016),0.004)
			part(g,"linen",Vector3(0,0.19,-0.32),Vector3(0.72,0.13,0.23),0.05)
			part(g,"wood",Vector3(0,0.12,-0.47),Vector3(1.0,0.76,0.06),0.02)
			for x in [-0.35,0.35]: part(g,"edge",Vector3(x,0.12,-0.433),Vector3(0.035,0.62,0.015),0.004)
		"chair","chairDesk":
			legs(g,-0.26,0.48)
			part(g,"wood",Vector3(0,-0.02,0),Vector3(0.96,0.09,0.94),0.035)
			part(g,"cloth",Vector3(0,0.043,0.025),Vector3(0.83,0.055,0.78),0.025)
			for x in [-0.38,0.38]: part(g,"wood",Vector3(x,0.24,-0.43),Vector3(0.09,0.52,0.09))
			for y in [0.14,0.29,0.45]: part(g,"wood",Vector3(0,y,-0.43),Vector3(0.78,0.07,0.065))
		"table","tableCoffee","desk":
			legs(g,-0.08,0.84)
			part(g,"wood",Vector3(0,0.42,0),Vector3(1,0.16,1),0.035)
			for z in [-0.40,0.40]: part(g,"edge",Vector3(0,0.28,z),Vector3(0.78,0.13,0.05))
			for x in [-0.40,0.40]: part(g,"edge",Vector3(x,0.28,0),Vector3(0.05,0.13,0.78))
			if key=="desk":
				part(g,"wood",Vector3(0.24,0.13,0.24),Vector3(0.36,0.25,0.45))
				handle(g,0.24,0.13,0.475)
		"loungeSofa":
			part(g,"edge",Vector3(0,-0.39,0),Vector3(0.88,0.20,0.86),0.035)
			part(g,"upholstery",Vector3(0,-0.19,0),Vector3(0.95,0.23,0.96),0.06)
			for x in [-0.24,0.24]:
				part(g,"upholstery",Vector3(x,0.005,0.12),Vector3(0.43,0.18,0.66),0.055)
				part(g,"upholstery",Vector3(x,0.25,-0.34),Vector3(0.44,0.49,0.25),0.07)
			for x in [-0.43,0.43]: part(g,"upholstery",Vector3(x,0.05,0.05),Vector3(0.14,0.44,0.90),0.06)
		"bookcaseOpen","bookcaseClosedDoors","kitchenCabinet","cabinetBedDrawer","bathroomCabinet","kitchenFridge","kitchenSink","kitchenStove":
			var shell: String = "paint" if key in ["kitchenFridge","kitchenSink","kitchenStove","bathroomCabinet"] else "wood"
			part(g,shell,Vector3(0,-0.45,0),Vector3(1,0.10,1))
			part(g,shell,Vector3(0,0,-0.46),Vector3(0.92,0.85,0.075))
			for x in [-0.46,0.46]: part(g,shell,Vector3(x,0,0),Vector3(0.08,0.85,1))
			if key=="kitchenSink":
				for x in [-0.39,0.39]: part(g,"metal",Vector3(x,0.43,0),Vector3(0.22,0.14,1))
				for z in [-0.38,0.38]: part(g,"metal",Vector3(0,0.43,z),Vector3(0.56,0.14,0.24))
				part(g,"dark",Vector3(0,0.24,0),Vector3(0.56,0.06,0.51))
				cylinder(g,"metal",Vector3(0,0.43,-0.30),0.04,0.14)
			else: part(g,shell,Vector3(0,0.45,0),Vector3(1,0.10,1),0.025)
			if key=="bookcaseOpen":
				for y in [-0.16,0.14,0.39]: part(g,"wood",Vector3(0,y,0),Vector3(0.87,0.045,0.91))
				for i in range(5):
					part(g,"paper" if i%2==0 else "cloth",Vector3(-0.34+float(i)*0.16,-0.035,-0.04),Vector3(0.10,0.20+float(i%3)*0.025,0.32),0.008)
				part(g,"paper",Vector3(0.18,0.255,0.02),Vector3(0.38,0.17,0.42),0.018)
			elif key=="kitchenFridge":
				for y in [-0.15,0.33]:
					part(g,"paint",Vector3(0,y,0.44),Vector3(0.89,0.55 if y<0 else 0.29,0.10),0.03)
					handle(g,-0.24,y,0.475,0.14)
			elif key=="kitchenStove":
				part(g,"dark",Vector3(0,-0.10,0.44),Vector3(0.78,0.46,0.08),0.02)
				part(g,"metal",Vector3(0,-0.10,0.49),Vector3(0.65,0.035,0.018))
				for x in [-0.24,0.24]:
					for z in [-0.24,0.24]: cylinder(g,"dark",Vector3(x,0.485,z),0.16,0.03)
				for i in range(4): cylinder(g,"metal",Vector3(-0.30+float(i)*0.20,0.32,0.485),0.06,0.03,Vector3.FORWARD)
			elif key=="cabinetBedDrawer":
				for y in [-0.28,0.0,0.28]:
					part(g,"wood",Vector3(0,y,0.44),Vector3(0.88,0.24,0.10))
					handle(g,0,y,0.475)
			else:
				for x in [-0.23,0.23]:
					part(g,shell,Vector3(x,-0.025,0.44),Vector3(0.43,0.76,0.09),0.015)
					part(g,"edge",Vector3(x,-0.025,0.49),Vector3(0.32,0.56,0.012),0.006)
					handle(g,x,-0.025,0.475,0.13)
		"cardboardBoxClosed","cardboardBoxOpen":
			part(g,"paper",Vector3(0,-0.45,0),Vector3(1,0.10,1))
			for s in [-1.0,1.0]:
				part(g,"paper",Vector3(s*0.47,0,0),Vector3(0.06,0.90,1))
				part(g,"paper",Vector3(0,0,s*0.47),Vector3(0.90,0.90,0.06))
			if key=="cardboardBoxClosed":
				part(g,"paper",Vector3(0,0.46,0),Vector3(1,0.08,1))
				part(g,"linen",Vector3(0,0.505,0),Vector3(0.15,0.008,0.98),0.002)
			else:
				for s in [-1.0,1.0]: part(g,"paper",Vector3(s*0.24,0.46,0),Vector3(0.42,0.06,0.9))
			part(g,"linen",Vector3(0.16,0.08,0.505),Vector3(0.26,0.17,0.008),0.002)
	var result := ArrayMesh.new()
	for category in g:
		var st: SurfaceTool = g[category]
		st.set_material(material(category))
		st.commit(result)
	cache[key] = result
	return result

static func fit(parent: Node3D,key: String,size: Vector3,yaw: float) -> Node3D:
	var mesh: ArrayMesh = model(key)
	if mesh==null or mesh.get_surface_count()==0: return null
	var pivot := Node3D.new()
	parent.add_child(pivot)
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	pivot.add_child(visual)
	visual.rotation.y = yaw
	var bounds: AABB = Transform3D(Basis(Vector3.UP,yaw),Vector3.ZERO)*mesh.get_aabb()
	var factor: Vector3 = size/bounds.size
	pivot.scale = factor
	pivot.position = -bounds.get_center()*factor
	pivot.set_meta("detailed_furniture",key)
	return pivot
