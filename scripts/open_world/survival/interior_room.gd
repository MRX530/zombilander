extends Node3D
## One instanced roofless room at a time, separate from the streamed exterior.
## The exterior simulation pauses while this compact interior is active.
func setup(at: Vector3) -> void:
	position = at
	box(Vector3(0,-0.15,0),Vector3(6,0.30,6),Color("#8d8674"),true)
	box(Vector3(-3,0.85,0),Vector3(0.18,1.7,6),Color("#b4ad98"),true)
	box(Vector3(3,0.85,0),Vector3(0.18,1.7,6),Color("#b4ad98"),true)
	box(Vector3(0,0.85,-3),Vector3(6,1.7,0.18),Color("#b4ad98"),true)
	box(Vector3(0,0.85,3),Vector3(6,1.7,0.18),Color("#b4ad98"),true)
	box(Vector3(-1.9,0.55,-1.9),Vector3(1.45,1.1,0.55),Color("#625a49"),true)
	box(Vector3(1.8,0.32,-1.7),Vector3(0.9,0.64,1.75),Color("#726b50"),true)
	box(Vector3(1.8,0.72,-1.7),Vector3(0.84,0.16,1.65),Color("#b3a591"),false)
	box(Vector3(-1.85,0.38,1.8),Vector3(0.8,0.76,0.8),Color("#77725f"),true)
	var label = Label3D.new()
	label.text = "Suministros"
	label.position = Vector3(-1.9,1.4,-1.9)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 28
	label.pixel_size = 0.008
	add_child(label)

func box(at: Vector3,size: Vector3,tint: Color,solid: bool) -> void:
	var node = MeshInstance3D.new()
	var mesh = BoxMesh.new()
	mesh.size = size
	node.mesh = mesh
	var material = StandardMaterial3D.new()
	material.albedo_color = tint
	node.material_override = material
	node.position = at
	add_child(node)
	if solid:
		var body = StaticBody3D.new()
		var collision = CollisionShape3D.new()
		var shape = BoxShape3D.new()
		shape.size = size
		collision.shape = shape
		body.position = at
		body.add_child(collision)
		add_child(body)
