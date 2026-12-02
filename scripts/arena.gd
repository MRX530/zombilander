extends Node3D

const Terrain = preload("res://scripts/terrain.gd")
const Art = preload("res://scripts/art_materials.gd")
const Detail = preload("res://scripts/scene_detail.gd")
const Living = preload("res://scripts/living_environment.gd")
var living: Node3D
var terrain: Node3D
var detail: Node3D
var solid_rects: Array = []
var solid_props: Array[Dictionary] = []
const HOUSE = Vector3(0, 0, -3)
const BENCH = Vector3(-5, 0, 2)
const LIMIT = 40.0
const OUTPOSTS = [Vector3(-24,0,6),Vector3(24,0,6),Vector3(0,0,24)]
var light: DirectionalLight3D
var environment: Environment
var door: MeshInstance3D
var barricades: Array[Node3D] = []
var house_meshes: Array[MeshInstance3D] = []
var house_faded: bool = false
var porch_light: OmniLight3D
var bench_light: OmniLight3D

func build() -> void:
	var world_env = WorldEnvironment.new()
	environment = Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#20292e")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#9ba7ad")
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.adjustment_enabled = true
	environment.adjustment_saturation = 0.78
	environment.adjustment_contrast = 1.06
	environment.ambient_light_energy = 0.55
	environment.fog_enabled = true
	environment.fog_light_color = Color("#505b5e")
	environment.fog_density = 0.009
	world_env.environment = environment
	add_child(world_env)
	light = DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-52, -32, 0)
	light.shadow_enabled = true
	light.shadow_bias = 0.075
	light.directional_shadow_max_distance = 50.0
	if OS.has_feature("mobile"):
		light.directional_shadow_max_distance = 24.0
	add_child(light)
	var ground = box(Vector3(0,-0.25,0),Vector3(84,0.5,84),Color("#48503b"))
	ground.material_override = Terrain.material(Color("#333d2b"),Color("#66704c"))
	var road_mat = Terrain.material(Color("#595344"),Color("#93856b"),1.7)
	box(Vector3(0,0.015,13),Vector3(2.8,0.03,29),Color("#77705c"),false).material_override = road_mat
	box(Vector3(0,0.016,6),Vector3(72,0.03,2.4),Color("#77705c"),false).material_override = road_mat
	for side in [-33.0,33.0]:
		box(Vector3(side,0.016,-9),Vector3(2.6,0.03,30),Color("#77705c"),false).material_override = road_mat
	box(Vector3(0,0.016,-21),Vector3(2.6,0.03,26),Color("#77705c"),false).material_override = road_mat
	var first_house_child = get_child_count()
	# House exterior: separate timber siding, foundation, roof, door and windows.
	box(HOUSE+Vector3(0,0.19,0),Vector3(6.25,0.38,5.25),Color("#585955"))
	box(HOUSE+Vector3(0,1.6,0),Vector3(6,2.8,5),Color("#8b8271"))
	for i in range(12):
		var h = 0.49 + i*0.21
		for sign_x in [-1,1]:
			box(HOUSE+Vector3(sign_x*3.02,h,0),Vector3(0.06,0.19,5.04),Color("#746c5d").lightened(float(i%3)*0.025),false)
		box(HOUSE+Vector3(0,h,2.52),Vector3(6.05,0.19,0.06),Color("#827966").lightened(float(i%3)*0.025),false)
	var left = box(HOUSE+Vector3(-1.65,3.53,0),Vector3(3.8,0.22,5.8),Color("#49413d"),false)
	left.rotation.z = deg_to_rad(23)
	var right = box(HOUSE+Vector3(1.65,3.53,0),Vector3(3.8,0.22,5.8),Color("#49413d"),false)
	right.rotation.z = deg_to_rad(-23)
	# Triangular gables close the roof; staggered shingle courses give a readable silhouette.
	var gable = MeshInstance3D.new()
	var prism = PrismMesh.new()
	prism.size = Vector3(5.98,1.24,4.98)
	gable.mesh = prism
	var gable_mat = StandardMaterial3D.new()
	gable_mat.albedo_color = Color("#827766")
	gable.material_override = gable_mat
	add_child(gable)
	gable.position = HOUSE+Vector3(0,3.56,0)
	for roof in [left,right]:
		for row in range(8):
			var x = -1.66+float(row)*0.47
			var shingle = box(roof.transform*Vector3(x,0.13,0),Vector3(0.45,0.04,5.84),Color("#4b4642").lightened(float(row%3)*0.027),false)
			shingle.rotation.z = roof.rotation.z
		for z in [-2.93,2.93]:
			var trim = box(roof.transform*Vector3(0,-0.08,z),Vector3(3.82,0.18,0.11),Color("#443f37"),false)
			trim.rotation.z = roof.rotation.z
	box(HOUSE+Vector3(0,4.27,0),Vector3(0.18,0.13,5.86),Color("#554e47"),false)
	box(HOUSE+Vector3(1.3,4.0,-1.0),Vector3(0.55,1.1,0.55),Color("#63534b"),false)
	door = box(HOUSE+Vector3(0,1.21,2.59),Vector3(0.96,2.05,0.14),Color("#4b3627"),false)
	for x in [-2.0,2.0]:
		box(HOUSE+Vector3(x,1.65,2.59),Vector3(1.22,0.93,0.12),Color("#302e28"),false)
		box(HOUSE+Vector3(x,1.65,2.67),Vector3(1.02,0.73,0.07),Color("#38494d"),false)
		box(HOUSE+Vector3(x,1.65,2.73),Vector3(0.07,0.78,0.07),Color("#5c5142"),false)
	# Door trim, porch steps, window frames and foundation detail.
	for x in [-0.56,0.56]:
		box(HOUSE+Vector3(x,1.22,2.72),Vector3(0.11,2.14,0.12),Color("#51483b"),false)
	box(HOUSE+Vector3(0,2.30,2.72),Vector3(1.23,0.12,0.12),Color("#51483b"),false)
	box(HOUSE+Vector3(0.34,1.16,2.70),Vector3(0.12,0.07,0.12),Color("#a18b5f"),false)
	for step in range(2):
		box(HOUSE+Vector3(0,0.075+step*0.11,3.20-step*0.31),Vector3(1.6,0.15+step*0.12,0.64),Color("#74706a"),false)
	for x in [-2.0,2.0]:
		for side in [-1.0,1.0]:
			box(HOUSE+Vector3(x+side*0.57,1.65,2.74),Vector3(0.10,0.98,0.10),Color("#a09680"),false)
			box(HOUSE+Vector3(x,1.65+side*0.45,2.74),Vector3(1.23,0.10,0.10),Color("#a09680"),false)
		box(HOUSE+Vector3(x,1.63,2.77),Vector3(1.08,0.065,0.09),Color("#736956"),false)
	for x in [-2.2,0.0,2.2]:
		box(HOUSE+Vector3(x,0.18,2.64),Vector3(1.9,0.13,0.06),Color("#434641"),false)
	for index in range(first_house_child,get_child_count()):
		var mesh = get_child(index) as MeshInstance3D
		if mesh != null:
			house_meshes.append(mesh)
	porch_light = OmniLight3D.new()
	porch_light.position = HOUSE+Vector3(0,2.65,3.1)
	porch_light.light_color = Color("#ffc080")
	porch_light.omni_range = 8.0
	porch_light.shadow_enabled = not OS.has_feature("mobile")
	add_child(porch_light)
	bench_light = OmniLight3D.new()
	bench_light.position = BENCH+Vector3(0,2.5,0)
	bench_light.light_color = Color("#ffdfad")
	bench_light.omni_range = 5.0
	add_child(bench_light)
	var sign_label = Label3D.new()
	sign_label.position = BENCH+Vector3(0,1.6,0)
	sign_label.text = "MESA DE TRABAJO"
	sign_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign_label.font_size = 36
	sign_label.pixel_size = 0.007
	add_child(sign_label)
	# The fence has clear, intentional openings and continuous colliders only
	# where rails exist. Remove the old isolated posts in passageways.
	for z in [-18.0,18.0]:
		for center in [-10.5,13.5]:
			var length = 15.0 if center<0 else 9.0
			for h in [0.4,0.95]:
				box(Vector3(center,h,z),Vector3(length,0.14,0.12),Color("#685740"),false)
			for index in range(ceili(length/2.0)+1):
				var offset = -length*0.5+length*float(index)/ceili(length/2.0)
				box(Vector3(center+offset,0.62,z),Vector3(0.18,1.24,0.18),Color("#544638"),false)
			add_obstacle("Fence",Vector3(center,0.62,z),Vector3(length+0.18,1.24,0.18))
	for xx in [-18.0,18.0]:
		for center in [-6.5,13.5]:
			var length = 23.0 if center<0 else 9.0
			for h in [0.4,0.95]:
				box(Vector3(xx,h,center),Vector3(0.12,0.14,length),Color("#685740"),false)
			for index in range(ceili(length/2.0)+1):
				var offset = -length*0.5+length*float(index)/ceili(length/2.0)
				box(Vector3(xx,0.62,center+offset),Vector3(0.18,1.24,0.18),Color("#544638"),false)
			add_obstacle("Fence",Vector3(xx,0.62,center),Vector3(0.18,1.24,length+0.18))
	box(BENCH+Vector3(0,0.98,0),Vector3(1.8,0.18,0.85),Color("#755739"))
	for x in [-0.72,0.72]:
		for z in [-0.28,0.28]:
			box(BENCH+Vector3(x,0.46,z),Vector3(0.15,0.92,0.15),Color("#554536"))
	for i in range(10):
		var x = -16.0 if i%2==0 else 16.0
		var z = -15.0 + (i/2.0)*6.0
		box(Vector3(x,0.025,z),Vector3(1.8,0.05,2.3),Color("#394632"),false)
	terrain = Terrain.new()
	add_child(terrain)
	detail = Detail.new()
	add_child(detail)
	detail.setup(self)
	living = Living.new()
	add_child(living)
	living.setup(self)
	# Populate after static props register their collision footprints.
	terrain.populate(HOUSE,BENCH,[],solid_rects)
	set_night(false)

func add_obstacle(label: String,center: Vector3,size: Vector3) -> StaticBody3D:
	# A single ground-level collider and its navigation clearance share the
	# same bounds. No duplicate mesh-shaped physics bodies are needed.
	var body = StaticBody3D.new()
	body.name = "Solid_"+label
	var collision = CollisionShape3D.new()
	var hull = BoxShape3D.new()
	hull.size = size
	collision.shape = hull
	body.add_child(collision)
	add_child(body)
	body.position = center
	var rect = [Vector3(center.x,0,center.z),Vector2(size.x*0.5+0.36,size.z*0.5+0.36)]
	solid_rects.append(rect)
	solid_props.append({"label":label,"body":body,"rect":rect,"size":size})
	return body

func box(pos: Vector3, size: Vector3, color: Color, solid: bool = true) -> MeshInstance3D:
	var mesh_instance = MeshInstance3D.new()
	var shape = BoxMesh.new()
	shape.size = size
	mesh_instance.mesh = shape
	var kind = "wood" if color.r>color.b*1.25 and color.g>color.b*1.10 else "stone"
	mesh_instance.material_override = Art.surface(kind,color)
	add_child(mesh_instance)
	mesh_instance.position = pos
	if solid:
		var body = StaticBody3D.new()
		var collision = CollisionShape3D.new()
		var hull = BoxShape3D.new()
		hull.size = size
		collision.shape = hull
		body.add_child(collision)
		mesh_instance.add_child(body)
	return mesh_instance

func set_night(night: bool) -> void:
	light.light_color = Color("#a4b9da") if night else Color("#e9d7bd")
	light.light_energy = 0.48 if night else 1.18
	environment.ambient_light_energy = 0.35 if night else 0.65
	environment.background_color = Color("#161d2b") if night else Color("#435052")
	porch_light.light_energy = 1.6 if night else 0.0
	bench_light.light_energy = 1.15 if night else 0.0

func reinforce(level: int) -> void:
	if level > 4:
		return
	for x in [-2.0,2.0]:
		var plank = box(HOUSE+Vector3(x,1.36+0.16*level,2.78),Vector3(1.45,0.14,0.12),Color("#78573c"),false)
		plank.rotation.z = -0.13 if level%2==0 else 0.13
		barricades.append(plank)
		house_meshes.append(plank)
		if house_faded:
			fade_mesh(plank,true)

func fade_mesh(mesh: MeshInstance3D, faded: bool) -> void:
	var material = mesh.material_override as StandardMaterial3D
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA if faded else BaseMaterial3D.TRANSPARENCY_DISABLED
	var color = material.albedo_color
	color.a = 0.22 if faded else 1.0
	material.albedo_color = color

func set_house_faded(faded: bool) -> void:
	if faded == house_faded:
		return
	house_faded = faded
	for mesh in house_meshes:
		fade_mesh(mesh,faded)

func make_pickup(pos: Vector3, is_metal: bool) -> Node3D:
	var root = Node3D.new()
	add_child(root)
	root.position = Vector3(pos.x,0.0,pos.z)
	var color = Color("#a5c3d8") if is_metal else Color("#c5995f")
	for i in range(3):
		var piece = box(Vector3.ZERO,Vector3(0.56,0.11,0.16) if is_metal else Vector3(0.68,0.12,0.21),color.lightened(i*0.08),false)
		piece.reparent(root,false)
		piece.position = Vector3(0,0.12+i*0.10,0)
		piece.rotation.y = i*0.55
	var label = Label3D.new()
	label.text = "METAL" if is_metal else "MADERA"
	label.position.y = 0.62
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 28
	label.pixel_size = 0.005
	label.modulate = color.lightened(0.45)
	root.add_child(label)
	return root

func make_trap(pos: Vector3) -> Node3D:
	var root = Node3D.new()
	add_child(root)
	root.position = Vector3(pos.x,0,pos.z)
	var base = box(Vector3.ZERO,Vector3(1.1,0.10,1.1),Color("#65462d"),false)
	base.reparent(root,false)
	base.position.y = 0.05
	for x in [-0.35,0.0,0.35]:
		for z in [-0.35,0.0,0.35]:
			var spike = MeshInstance3D.new()
			var cone = CylinderMesh.new()
			cone.top_radius = 0.0
			cone.bottom_radius = 0.10
			cone.height = 0.35
			spike.mesh = cone
			var mat = StandardMaterial3D.new()
			mat.albedo_color = Color("#aeb0ad")
			spike.material_override = mat
			root.add_child(spike)
			spike.position = Vector3(x,0.25,z)
	return root
