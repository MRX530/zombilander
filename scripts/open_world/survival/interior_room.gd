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
	var width := 9.0 if shop else 7.0
	var floor_tint := Color("#a69e83") if shop else Color("#876d54")
	var walls := Color("#afbaa1") if shop else Color("#b4ad98")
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
		container("crate","Caja de suministros",Vector3(-2.35,0,-2.45),Vector3(1.4,1.0,0.75),Color("#706046"),["food","water","wood","scrap","cloth","herbs","antiseptic","dirty_water","seeds","fuel"])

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
