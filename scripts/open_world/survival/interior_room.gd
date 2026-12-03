extends Node3D
## The real entrance is represented by an operable leaf inside the cutaway.
const ENTRY := Vector3(0,0,3.45)
var containers: Array[Dictionary] = []
var door_mesh: MeshInstance3D
var door_shape: CollisionShape3D

func setup(at: Vector3,kind: String) -> void:
	position = at
	var shop := kind=="shop"
	var house := kind=="house"
	var width := 7.0 if house else 9.0
	var floor_tint := Color("#876d54") if house else Color("#a69e83")
	var walls := Color("#b4ad98") if house else Color("#afbaa1")
	match kind:
		"pharmacy":
			floor_tint = Color("#a4b4ae")
			walls = Color("#bbc8b9")
		"hardware":
			floor_tint = Color("#71695a")
			walls = Color("#9c8965")
		"warehouse":
			width = 11.0
			floor_tint = Color("#777672")
			walls = Color("#8e8d83")
		"clinic":
			floor_tint = Color("#899d9a")
			walls = Color("#aec1b8")
	box(Vector3(0,-0.15,0),Vector3(width,0.3,8),floor_tint,true)
	box(Vector3(-width*0.5,0.75,0),Vector3(0.18,1.5,8),walls,true)
	box(Vector3(width*0.5,0.42,0),Vector3(0.18,0.84,8),walls,true)
	box(Vector3(0,0.75,-4),Vector3(width,1.5,0.18),walls,true)
	var wing := (width-1.4)*0.5
	for side in [-1.0,1.0]:
		box(Vector3(side*(0.7+wing*0.5),0.42,4),Vector3(wing,0.84,0.18),walls,true)
		box(Vector3(side*(width*0.5-1.05),0.86,-3.89),Vector3(1.25,0.48,0.04),Color("#5d8a92"),false)
	door_mesh = box(Vector3(0,0.82,3.92),Vector3(1.4,1.64,0.12),Color("#525746"),false)
	var threshold := StaticBody3D.new()
	threshold.position = door_mesh.position
	add_child(threshold)
	door_shape = collider(threshold,Vector3(1.4,1.64,0.12))
	if shop:
		box(Vector3(-2.8,0.55,1.4),Vector3(2.2,1.1,0.65),Color("#846f55"),true)
		box(Vector3(2.9,0.58,-1.8),Vector3(3,1.16,0.18),walls,true)
		container("cooler","Nevera",Vector3(-3.5,0,-2.9),Vector3(1.0,1.5,0.75),Color("#a7c0b6"),["water","dirty_water","food"])
		container("shelves","Estantes",Vector3(-1.0,0,-1.3),Vector3(0.8,1.35,2.2),Color("#8a845e"),["cloth","herbs","antiseptic","seeds"])
		container("stockroom","Almacén",Vector3(3.4,0,-3.05),Vector3(1.4,0.96,1.0),Color("#625440"),["wood","scrap","fuel"])
	elif house:
		box(Vector3(0,0.66,-2.75),Vector3(0.18,1.32,2.5),walls,true)
		box(Vector3(1.8,0.32,-2.5),Vector3(1.1,0.64,2.0),Color("#746d4d"),true)
		box(Vector3(1.8,0.68,-2.5),Vector3(1.03,0.12,1.92),Color("#c0ad94"),false)
		container("pantry","Despensa",Vector3(-2.7,0,-2.8),Vector3(1.05,1.20,0.65),Color("#615544"),["food","water","dirty_water","seeds"])
		container("wardrobe","Armario",Vector3(2.8,0,-0.8),Vector3(0.72,1.42,1.25),Color("#654a38"),["wood","cloth","herbs"])
		container("cabinet","Gabinete",Vector3(-2.5,0,1.75),Vector3(0.9,0.9,0.68),Color("#837c6e"),["antiseptic","scrap","fuel"])
	else:
		match kind:
			"pharmacy": pharmacy(walls)
			"hardware": hardware()
			"clinic": clinic(walls)
			_: warehouse()

func pharmacy(walls: Color) -> void:
	# The side opening connects the sales floor and the dispensary.
	box(Vector3(-0.85,0.58,-0.85),Vector3(4.5,1.16,0.24),walls,true)
	box(Vector3(-0.85,1.16,-0.85),Vector3(4.5,0.14,0.42),Color("#607d75"),false)
	container("counter","Vitrina",Vector3(-3.42,0,1.15),Vector3(0.72,1.0,1.8),Color("#87aaa2"),["food","cloth","seeds"])
	container("medicine","Estante de medicamentos",Vector3(-2.65,0,-3.44),Vector3(2.3,1.55,0.58),Color("#c4d0ba"),["antiseptic","herbs"])
	container("cold_storage","Nevera de farmacia",Vector3(3.61,0,-2.32),Vector3(0.95,1.50,0.95),Color("#83a299"),["water","dirty_water","wood","scrap","fuel"])

func hardware() -> void:
	box(Vector3(-0.78,0.55,-1.34),Vector3(0.78,1.10,2.55),Color("#9e8354"),true)
	box(Vector3(1.55,0.62,-2.73),Vector3(1.35,1.24,0.47),Color("#b09362"),true)
	container("fasteners","Cajones de herramientas",Vector3(-3.58,0,-1.22),Vector3(0.82,1.12,2.3),Color("#817c6d"),["scrap","cloth"])
	container("materials","Estiba de materiales",Vector3(-2.39,0,-3.27),Vector3(2.07,0.8,0.9),Color("#917450"),["wood","seeds"])
	container("chemicals","Armario de suministros",Vector3(3.62,0,0.05),Vector3(0.92,1.52,1.35),Color("#756942"),["fuel","water","dirty_water","food","herbs","antiseptic"])

func warehouse() -> void:
	box(Vector3(0,0.10,-2.6),Vector3(2.8,0.2,2.3),Color("#9c8857"),false)
	box(Vector3(4.83,0.48,-2.9),Vector3(0.8,0.96,1.3),Color("#786154"),true)
	container("crate","Caja de suministros",Vector3(-4.1,0,1.75),Vector3(1.4,1.0,0.75),Color("#706046"),["food","water","dirty_water"])
	container("pallets","Palés de carga",Vector3(-3.6,0,-2.65),Vector3(2.15,1.2,1.45),Color("#8b7051"),["wood","cloth","scrap","seeds"])
	container("dispatch","Gabinete de expedición",Vector3(3.85,0,0.22),Vector3(1.12,1.33,1.14),Color("#6c7471"),["fuel","herbs","antiseptic"])

func clinic(walls: Color) -> void:
	box(Vector3(0,0.72,-2.5),Vector3(0.18,1.44,3),walls,true)
	box(Vector3(2.7,0.4,-1.5),Vector3(1.02,0.8,1.9),Color("#d3d4bd"),true)
	box(Vector3(2.7,0.84,-2.13),Vector3(0.84,0.12,0.44),Color("#a5c2bb"),false)
	box(Vector3(-2.32,0.5,0.6),Vector3(2.1,1.0,0.62),Color("#76968c"),true)
	container("triage","Carro de curas",Vector3(3.55,0,0.48),Vector3(0.7,0.95,0.8),Color("#b9c9be"),["cloth","water","dirty_water"])
	container("medical_locker","Armario clínico",Vector3(2.66,0,-3.48),Vector3(1.23,1.49,0.55),Color("#688c83"),["antiseptic","herbs"])
	container("staff_room","Armario de personal",Vector3(-3.05,0,-2.78),Vector3(1.25,1.45,0.85),Color("#798881"),["food","wood","scrap","seeds","fuel"])

func container(slot: String,title: String,at: Vector3,size: Vector3,tint: Color,items: Array) -> void:
	var node := box(at+Vector3.UP*size.y*0.5,size,tint,true)
	var label := Label3D.new()
	label.text = title
	label.position = Vector3.UP*(size.y*0.5+0.22)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 28
	label.pixel_size = 0.008
	node.add_child(label)
	containers.append({"slot":slot,"label":label,"title":title,"at":at,"items":items})

func nearest(at: Vector3) -> Dictionary:
	var local := to_local(at)
	var best: Dictionary = {}
	var distance := 1.95
	for entry in containers:
		var reach := Vector2(local.x,local.z).distance_to(Vector2(entry.at.x,entry.at.z))
		if reach>=distance: continue
		var start := at+Vector3.UP*0.45
		var target := to_global(entry.at+Vector3.UP*0.45)
		var query := PhysicsRayQueryParameters3D.create(start,target)
		# The ray starts inside the player capsule. Only colliders between the
		# player and the furniture can block reach.
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if not hit.is_empty() and hit.collider!=entry.label.get_parent().get_child(0): continue
		distance = reach
		best = entry
	return best

func near_exit(at: Vector3) -> bool:
	return to_local(at).distance_to(ENTRY)<1.55

func show_searched(slots: Dictionary) -> void:
	for entry in containers:
		entry.label.text = entry.title+(" · revisado" if slots.has(entry.slot) else "")

func set_door(state: String) -> void:
	door_mesh.visible = state!="broken"
	door_mesh.rotation.y = PI*0.5 if state=="open" else 0.0
	door_mesh.position.x = -0.64 if state=="open" else 0.0
	door_shape.set_deferred("disabled",state in ["open","broken"])

func box(at: Vector3,size: Vector3,tint: Color,solid: bool) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	node.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	node.material_override = material
	node.position = at
	add_child(node)
	if solid:
		var body := StaticBody3D.new()
		collider(body,size)
		node.add_child(body)
	return node

func collider(body: StaticBody3D,size: Vector3) -> CollisionShape3D:
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)
	return collision
