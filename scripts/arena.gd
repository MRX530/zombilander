extends Node3D

const HOUSE = Vector3(0, 0, -3)
const BENCH = Vector3(-5, 0, 2)
const LIMIT = 17.0
var light: DirectionalLight3D
var environment: Environment
var door: MeshInstance3D
var barricades: Array[Node3D] = []

func build() -> void:
	var world_env = WorldEnvironment.new()
	environment = Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#20292e")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#a3aaa4")
	environment.ambient_light_energy = 0.55
	environment.fog_enabled = true
	environment.fog_light_color = Color("#505b5e")
	environment.fog_density = 0.009
	world_env.environment = environment
	add_child(world_env)
	light = DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-52, -32, 0)
	light.shadow_enabled = true
	add_child(light)
	box(Vector3(0,-0.25,0),Vector3(38,0.5,38),Color("#48503b"))
	box(Vector3(0,0.015,6),Vector3(2.8,0.03,16),Color("#77705c"),false)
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
	box(HOUSE+Vector3(1.3,4.0,-1.0),Vector3(0.55,1.1,0.55),Color("#63534b"),false)
	door = box(HOUSE+Vector3(0,1.21,2.59),Vector3(0.96,2.05,0.14),Color("#4b3627"),false)
	for x in [-2.0,2.0]:
		box(HOUSE+Vector3(x,1.65,2.59),Vector3(1.22,0.93,0.12),Color("#302e28"),false)
		box(HOUSE+Vector3(x,1.65,2.67),Vector3(1.02,0.73,0.07),Color("#38494d"),false)
		box(HOUSE+Vector3(x,1.65,2.73),Vector3(0.07,0.78,0.07),Color("#5c5142"),false)
	for i in range(-16,17,2):
		for z in [-18.0,18.0]:
			box(Vector3(i,0.62,z),Vector3(0.18,1.24,0.18),Color("#544638"),false)
		for x in [-18.0,18.0]:
			box(Vector3(x,0.62,i),Vector3(0.18,1.24,0.18),Color("#544638"),false)
	for h in [0.4,0.95]:
		for z in [-18.0,18.0]:
			box(Vector3(0,h,z),Vector3(36,0.14,0.12),Color("#685740"),false)
		for x in [-18.0,18.0]:
			box(Vector3(x,h,0),Vector3(0.12,0.14,36),Color("#685740"),false)
	box(BENCH+Vector3(0,0.98,0),Vector3(1.8,0.18,0.85),Color("#755739"))
	for x in [-0.72,0.72]:
		for z in [-0.28,0.28]:
			box(BENCH+Vector3(x,0.46,z),Vector3(0.15,0.92,0.15),Color("#554536"))
	for i in range(10):
		var x = -16.0 if i%2==0 else 16.0
		var z = -15.0 + (i/2.0)*6.0
		box(Vector3(x,0.025,z),Vector3(1.8,0.05,2.3),Color("#394632"),false)
	set_night(false)

func box(pos: Vector3, size: Vector3, color: Color, solid: bool = true) -> MeshInstance3D:
	var mesh_instance = MeshInstance3D.new()
	var shape = BoxMesh.new()
	shape.size = size
	mesh_instance.mesh = shape
	var material = StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.92
	mesh_instance.material_override = material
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
	light.light_color = Color("#a4b9f2") if night else Color("#f0dbb6")
	light.light_energy = 0.48 if night else 1.18
	environment.ambient_light_energy = 0.35 if night else 0.65
	environment.background_color = Color("#161d2b") if night else Color("#435052")

func reinforce(level: int) -> void:
	if level > 4:
		return
	for x in [-2.0,2.0]:
		var plank = box(HOUSE+Vector3(x,1.36+0.16*level,2.78),Vector3(1.45,0.14,0.12),Color("#78573c"),false)
		plank.rotation.z = -0.13 if level%2==0 else 0.13
		barricades.append(plank)
