extends Node3D
const Roadside = preload("res://scripts/open_world/terrain/roadside_visual.gd")
const Transport = preload("res://scripts/open_world/survival/transport.gd")
var model: Node3D
var body: StaticBody3D

func setup() -> void:
	model = Roadside.new()
	add_child(model)
	model.make_vehicle("pickup",Transport.SIZE,1)
	body = StaticBody3D.new()
	var collider = CollisionShape3D.new()
	var shape = BoxShape3D.new()
	shape.size = Transport.SIZE
	collider.shape = shape
	collider.position.y = Transport.SIZE.y*0.5+0.10
	body.add_child(collider)
	add_child(body)
	body.collision_layer = 0
	body.collision_mask = 0
	hide()

func sync(at: Vector3,heading: float,parked: bool,shown: bool) -> void:
	visible = shown
	position = at
	rotation.y = heading
	body.collision_layer = 1 if shown and parked else 0
