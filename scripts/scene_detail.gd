extends Node3D
const Art = preload("res://scripts/art_materials.gd")
var arena
var pieces: int = 0

func setup(world) -> void:
	arena = world
	for p in [Vector3(-11,0,9),Vector3(14,0,-10),Vector3(-30,0,-18)]:
		make_car(p)
	for p in [Vector3(-28,0,-18),Vector3(28,0,-18),Vector3(5,0,-28)]:
		make_lamp(p)
	for p in [Vector3(-29,0,-20),Vector3(29,0,-20),Vector3(4,0,-28)]:
		make_crate(p)
	for p in [Vector3(-13,0,15),Vector3(13,0,15),Vector3(-12,0,-15),Vector3(12,0,-15)]:
		make_barrel(p)

func mesh(parent: Node3D,shape: Mesh,pos: Vector3,tint: Color,kind: String) -> MeshInstance3D:
	var node = MeshInstance3D.new()
	node.mesh = shape
	node.material_override = Art.surface(kind,tint)
	node.position = pos
	parent.add_child(node)
	pieces += 1
	return node

func block(parent: Node3D,pos: Vector3,size: Vector3,tint: Color,kind: String) -> MeshInstance3D:
	var shape = BoxMesh.new()
	shape.size = size
	return mesh(parent,shape,pos,tint,kind)

func cylinder(parent: Node3D,pos: Vector3,radius: float,height: float,tint: Color,kind: String) -> MeshInstance3D:
	var shape = CylinderMesh.new()
	shape.top_radius = radius
	shape.bottom_radius = radius
	shape.height = height
	shape.radial_segments = 16
	shape.rings = 1
	return mesh(parent,shape,pos,tint,kind)

func make_car(pos: Vector3) -> void:
	# Original faceted vehicle silhouette with sloping windshield, roof and hood.
	# Decorative and deliberately outside the principal road/path network.
	var root = Node3D.new()
	add_child(root)
	root.position = pos
	root.rotation.y = 0.38
	var profile = [Vector2(-2.0,0.46),Vector2(-2.0,0.78),Vector2(-1.1,0.90),Vector2(-0.48,1.46),Vector2(0.64,1.46),Vector2(1.29,0.90),Vector2(2.02,0.77),Vector2(2.02,0.45)]
	var surface = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(profile.size()):
		var j = (i+1)%profile.size()
		var aa = Vector3(-0.84,profile[i].y,profile[i].x)
		var bb = Vector3(-0.84,profile[j].y,profile[j].x)
		var cc = Vector3(0.84,profile[j].y,profile[j].x)
		var dd = Vector3(0.84,profile[i].y,profile[i].x)
		for point in [aa,bb,cc,aa,cc,dd]:
			surface.add_vertex(point)
	for side in [-1.0,1.0]:
		for i in range(1,profile.size()-1):
			var verts = [profile[0],profile[i],profile[i+1]]
			if side>0: verts.reverse()
			for q in verts:
				surface.add_vertex(Vector3(side*0.84,q.y,q.x))
	surface.generate_normals()
	var body = mesh(root,surface.commit(),Vector3.ZERO,Color("#666b5d"),"metal")
	(body.material_override as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
	for side in [-1.0,1.0]:
		block(root,Vector3(side*0.846,1.19,0.07),Vector3(0.025,0.35,1.10),Color("#303e41"),"metal")
		for z in [-1.27,1.30]:
			var wheel = cylinder(root,Vector3(side*0.84,0.40,z),0.39,0.30,Color("#242725"),"fabric")
			wheel.rotation.z = PI*0.5
			var hub = cylinder(root,Vector3(side*1.0,0.40,z),0.19,0.035,Color("#7c8179"),"metal")
			hub.rotation.z = PI*0.5
		block(root,Vector3(side*0.57,0.67,2.03),Vector3(0.32,0.18,0.06),Color("#bbb297"),"metal")
		block(root,Vector3(side*0.60,0.65,-2.02),Vector3(0.28,0.16,0.06),Color("#703c33"),"metal")
	for z in [-1.99,2.03]:
		block(root,Vector3(0,0.49,z),Vector3(1.76,0.16,0.16),Color("#424642"),"metal")
	# Non-solid props keep existing navigation and save compatibility.

func make_crate(pos: Vector3) -> void:
	var root = Node3D.new()
	add_child(root)
	root.position = pos
	block(root,Vector3(0,0.38,0),Vector3(1.05,0.76,0.85),Color("#79634a"),"wood")
	for y in [0.12,0.66]:
		block(root,Vector3(0,y,0.44),Vector3(1.12,0.12,0.08),Color("#4c4437"),"wood")
		block(root,Vector3(0,y,-0.44),Vector3(1.12,0.12,0.08),Color("#4c4437"),"wood")

func make_barrel(pos: Vector3) -> void:
	var root = Node3D.new()
	add_child(root)
	root.position = pos
	cylinder(root,Vector3(0,0.48,0),0.36,0.96,Color("#655d4a"),"metal")
	for y in [0.08,0.34,0.66,0.92]:
		cylinder(root,Vector3(0,y,0),0.375,0.045,Color("#41443b"),"metal")

func make_lamp(pos: Vector3) -> void:
	var root = Node3D.new()
	add_child(root)
	root.position = pos
	cylinder(root,Vector3(0,1.8,0),0.075,3.6,Color("#535c56"),"metal")
	block(root,Vector3(0,3.55,0.35),Vector3(0.14,0.13,0.8),Color("#535c56"),"metal")
	var glass = block(root,Vector3(0,3.45,0.67),Vector3(0.36,0.16,0.42),Color("#a69b72"),"metal")
	(glass.material_override as StandardMaterial3D).emission_enabled = true
	(glass.material_override as StandardMaterial3D).emission = Color("#9b8352")
	(glass.material_override as StandardMaterial3D).emission_energy_multiplier = 0.4
