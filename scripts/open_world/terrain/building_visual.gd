extends Node3D
## Lightweight exterior proxy. Collisions/interiors belong to later modules.
## Local placement relative to the owning chunk supports future origin shifts.
const Grid = preload("res://scripts/open_world/core/chunk_coordinates.gd")
static var materials: Dictionary = {}
var details: Array[MeshInstance3D] = []

func set_detail(enabled: bool) -> void:
	for item in details: item.visible = enabled

static func material_for(tint: Color) -> StandardMaterial3D:
	if not materials.has(tint):
		var value = StandardMaterial3D.new()
		value.albedo_color = tint
		value.roughness = 0.93
		materials[tint] = value
	return materials[tint]

func block(center: Vector3,size: Vector3,tint: Color) -> MeshInstance3D:
	var node = MeshInstance3D.new()
	var shape = BoxMesh.new()
	shape.size = size
	node.mesh = shape
	node.material_override = material_for(tint)
	node.position = center
	add_child(node)
	return node

func setup(data: Dictionary) -> void:
	assert(get_child_count()==0)
	var p: Vector2 = data.position-Vector2(data.cell)*Grid.CHUNK_SIZE
	var floor_y: float = data.floor_y
	position = Vector3(p.x,floor_y,p.y)
	var size: Vector2 = data.footprint
	var h: float = data.height
	var foundation: float = floor_y-float(data.foundation_y)
	var tint: Color = [Color("#8e8877"),Color("#a09b83"),Color("#747f7b")][int(data.variant)]
	block(Vector3(0,-foundation*0.5,0),Vector3(size.x,foundation,size.y),Color("#565a54"))
	block(Vector3(0,h*0.5,0),Vector3(size.x,h,size.y),tint)
	if data.kind=="house":
		var roof_height: float = 0.95
		var roof = MeshInstance3D.new()
		var prism = PrismMesh.new()
		prism.size = Vector3(size.x+0.4,roof_height,size.y+0.4)
		roof.mesh = prism
		roof.position = Vector3(0,h+roof_height*0.5,0)
		roof.material_override = material_for(Color("#514b45"))
		add_child(roof)
	else:
		block(Vector3(0,h+0.12,0),Vector3(size.x+0.3,0.24,size.y+0.3),Color("#525b59"))
	var front: Vector2 = data.facing
	var side: Vector2 = Vector2(-front.y,front.x)
	var depth: float = size.x*0.5 if absf(front.x)>0.5 else size.y*0.5
	var door_width: float = 1.7 if data.kind=="warehouse" else 0.95
	var door_height: float = 2.35 if data.kind=="warehouse" else 1.95
	var face_center: Vector2 = front*(depth+0.025)
	var door_size = Vector3(0.08,door_height,door_width) if absf(front.x)>0.5 else Vector3(door_width,door_height,0.08)
	details.append(block(Vector3(face_center.x,door_height*0.5,face_center.y),door_size,Color("#41413a")))
	for offset in [-1.6,1.6]:
		var window_pos: Vector2 = face_center+side*float(offset)
		var window_size = Vector3(0.08,0.8,0.85) if absf(front.x)>0.5 else Vector3(0.85,0.8,0.08)
		details.append(block(Vector3(window_pos.x,1.65,window_pos.y),window_size,Color("#3b494b")))
