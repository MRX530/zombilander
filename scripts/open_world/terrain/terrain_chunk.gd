extends Node3D
## Visual/physics adapter for one chunk. Does not own streaming decisions.
const Builder = preload("res://scripts/open_world/terrain/chunk_mesh.gd")
static var default_material: StandardMaterial3D

static func biome_material() -> StandardMaterial3D:
	if default_material==null:
		default_material = StandardMaterial3D.new()
		default_material.vertex_color_use_as_albedo = true
		default_material.roughness = 0.95
	return default_material

func setup(data: Dictionary,material: Material = null) -> void:
	assert(get_child_count()==0)
	var origin: Vector2 = data.origin
	position = Vector3(origin.x,0.0,origin.y)
	var visual = MeshInstance3D.new()
	visual.mesh = Builder.to_mesh(data)
	visual.material_override = material if material!=null else biome_material()
	add_child(visual)
	var body = StaticBody3D.new()
	var collision = CollisionShape3D.new()
	var shape = ConcavePolygonShape3D.new()
	shape.set_faces(Builder.collision_faces(data))
	shape.backface_collision = true
	collision.shape = shape
	body.add_child(collision)
	add_child(body)
