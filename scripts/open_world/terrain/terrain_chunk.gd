extends Node3D
## Visual/physics adapter for one chunk. Does not own streaming decisions.
const Builder = preload("res://scripts/open_world/terrain/chunk_mesh.gd")
const Surfaces = preload("res://scripts/open_world/terrain/surface_library.gd")
const Photo = preload("res://scripts/open_world/terrain/photographic_surfaces.gd")
static var default_material: ShaderMaterial
static var pilot_material: ShaderMaterial

static func biome_material() -> ShaderMaterial:
	if default_material==null:
		default_material = ShaderMaterial.new()
		default_material.shader = preload("res://shaders/open_world_surface.gdshader")
		default_material.set_shader_parameter("soil_detail",Surfaces.tile("soil"))
		default_material.set_shader_parameter("asphalt_detail",Surfaces.tile("asphalt"))
		Photo.bind(default_material)
	return default_material

static func pilot_biome_material() -> ShaderMaterial:
	if pilot_material==null:
		pilot_material=biome_material().duplicate() as ShaderMaterial
		pilot_material.set_shader_parameter("tropical_pilot",true)
	return pilot_material

static func update_surface_parameter(key: String,value: Variant) -> void:
	biome_material().set_shader_parameter(key,value)
	if pilot_material!=null: pilot_material.set_shader_parameter(key,value)

func setup(data: Dictionary,material: Material = null) -> void:
	assert(get_child_count()==0)
	var origin: Vector2 = data.origin
	set_meta("grade_origin",origin)
	set_meta("grade_tiles",data.get("grade_tiles",{}))
	set_meta("grade_stats",data.get("grade_stats",{}))
	position = Vector3(origin.x,0.0,origin.y)
	var visual = MeshInstance3D.new()
	visual.mesh = Builder.to_mesh(data)
	visual.material_override = material if material!=null else (pilot_biome_material() if data.cell in [Vector2i(-1,0),Vector2i(0,0)] else biome_material())
	add_child(visual)
	var body = StaticBody3D.new()
	var collision = CollisionShape3D.new()
	var shape = ConcavePolygonShape3D.new()
	shape.set_faces(Builder.collision_faces(data))
	shape.backface_collision = true
	collision.shape = shape
	body.add_child(collision)
	add_child(body)
