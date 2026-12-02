extends Node3D
## Visual/physics adapter for one chunk. Does not own streaming decisions.
const Builder = preload("res://scripts/open_world/terrain/chunk_mesh.gd")
static var default_material: StandardMaterial3D

static func biome_material() -> StandardMaterial3D:
	if default_material==null:
		default_material = StandardMaterial3D.new()
		default_material.vertex_color_use_as_albedo = true
		default_material.roughness = 0.95
		default_material.albedo_texture = ground_texture()
		default_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		default_material.uv1_scale = Vector3(16,16,1)
	return default_material

# A small shared repeatable micro-detail tile. The original biome/road vertex
# colors remain authoritative; this only supplies fine soil/asphalt variation.
static func ground_texture() -> ImageTexture:
	var image = Image.create(128,128,false,Image.FORMAT_RGB8)
	for y in range(128):
		for x in range(128):
			var grain: float = float(posmod(hash([x,y,1741]),256))/255.0
			var broad: float = sin(float(x)*TAU/32.0)*sin(float(y)*TAU/64.0)
			var value: float = clampf(0.91+0.09*(grain-0.5)+0.045*broad,0.0,1.0)
			image.set_pixel(x,y,Color(value,value,value))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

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
