extends Node3D
const Art = preload("res://scripts/art_materials.gd")
var arena
var pieces: int = 0
var vehicles: Array[Dictionary] = []

func setup(world) -> void:
	arena = world
	make_car(Vector3(-11,0,9),"pickup",PI*0.5,4.8)
	make_car(Vector3(14,0,-10),"sports",0.0,4.5)
	make_car(Vector3(-29,0,-16),"truck",0.0,5.6)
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

func make_car(pos: Vector3,kind: String,yaw: float,length: float) -> void:
	var path = "res://assets/models/apocalypse/"+kind+".gltf"
	var scene = load(path) as PackedScene
	if scene==null:
		push_error("Missing vehicle: "+path)
		return
	var root = Node3D.new()
	root.name = "Vehicle_"+kind
	add_child(root)
	root.position = pos
	var model = scene.instantiate() as Node3D
	root.add_child(model)
	# Measure every visible mesh, including the four wheels. Ground and center
	# the imported model before rotating it along the road.
	var bounds = AABB()
	var found = false
	var count = 0
	for item in model.find_children("*","MeshInstance3D",true,false):
		var part = item as MeshInstance3D
		if part.mesh==null: continue
		var b = model.global_transform.affine_inverse()*part.global_transform*part.get_aabb()
		bounds = bounds.merge(b) if found else b
		found = true
		count += 1
		for i in range(part.mesh.get_surface_count()):
			var original = part.get_active_material(i)
			if original is StandardMaterial3D:
				var mat = original.duplicate() as StandardMaterial3D
				mat.albedo_color *= Color("#b4b6a9")
				mat.roughness = maxf(mat.roughness,0.76)
				part.set_surface_override_material(i,mat)
	if not found or bounds.size.z<0.01:
		root.queue_free()
		push_error("Empty vehicle mesh: "+kind)
		return
	var scale_value = length/bounds.size.z
	model.scale *= scale_value
	model.position = -Vector3(bounds.get_center().x,bounds.position.y,bounds.get_center().z)*scale_value
	root.rotation.y = yaw
	var measured = bounds.size*scale_value
	# Axis-aligned parking orientation makes nav and physics footprints exact.
	var size = Vector3(measured.z,measured.y,measured.x) if absf(sin(yaw))>0.5 else measured
	var body = arena.add_obstacle(kind,pos+Vector3(0,size.y*0.5,0),size)
	vehicles.append({"kind":kind,"node":root,"model":model,"body":body,"size":size,"meshes":count})
	pieces += count

func make_crate(pos: Vector3) -> void:
	arena.add_obstacle("Crate",pos+Vector3(0,0.38,0),Vector3(1.12,0.76,0.96))
	var root = Node3D.new()
	add_child(root)
	root.position = pos
	block(root,Vector3(0,0.38,0),Vector3(1.05,0.76,0.85),Color("#79634a"),"wood")
	for y in [0.12,0.66]:
		block(root,Vector3(0,y,0.44),Vector3(1.12,0.12,0.08),Color("#4c4437"),"wood")
		block(root,Vector3(0,y,-0.44),Vector3(1.12,0.12,0.08),Color("#4c4437"),"wood")

func make_barrel(pos: Vector3) -> void:
	arena.add_obstacle("Barrel",pos+Vector3(0,0.48,0),Vector3(0.75,0.96,0.75))
	var root = Node3D.new()
	add_child(root)
	root.position = pos
	cylinder(root,Vector3(0,0.48,0),0.36,0.96,Color("#655d4a"),"metal")
	for y in [0.08,0.34,0.66,0.92]:
		cylinder(root,Vector3(0,y,0),0.375,0.045,Color("#41443b"),"metal")

func make_lamp(pos: Vector3) -> void:
	arena.add_obstacle("Lamp",pos+Vector3(0,1.8,0),Vector3(0.15,3.6,0.15))
	var root = Node3D.new()
	add_child(root)
	root.position = pos
	cylinder(root,Vector3(0,1.8,0),0.075,3.6,Color("#535c56"),"metal")
	block(root,Vector3(0,3.55,0.35),Vector3(0.14,0.13,0.8),Color("#535c56"),"metal")
	var glass = block(root,Vector3(0,3.45,0.67),Vector3(0.36,0.16,0.42),Color("#a69b72"),"metal")
	(glass.material_override as StandardMaterial3D).emission_enabled = true
	(glass.material_override as StandardMaterial3D).emission = Color("#9b8352")
	(glass.material_override as StandardMaterial3D).emission_energy_multiplier = 0.4
