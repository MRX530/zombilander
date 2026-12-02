extends Node3D
## Visual/physics adapter for one chunk. Does not own streaming decisions.
const Builder = preload("res://scripts/open_world/terrain/chunk_mesh.gd")
static var default_material: ShaderMaterial

static func biome_material() -> ShaderMaterial:
	if default_material==null:
		default_material = ShaderMaterial.new()
		default_material.shader = preload("res://shaders/open_world_surface.gdshader")
		default_material.set_shader_parameter("soil_detail",surface_texture(false))
		default_material.set_shader_parameter("asphalt_detail",surface_texture(true))
	return default_material

# Tileable multi-scale texture: mottled earth/grass and darker aggregate asphalt.
# Created once, reused by all terrain meshes, with mipmaps for distant surfaces.
static func surface_texture(paved: bool) -> ImageTexture:
	var image = Image.create(128,128,false,Image.FORMAT_RGB8)
	for y in range(128):
		for x in range(128):
			var u: float = float(x)*TAU/128.0
			var v: float = float(y)*TAU/128.0
			var grain: float = float(posmod(hash([x,y,907 if paved else 1741]),256))/255.0
			var blotch: float = sin(3.0*u+sin(2.0*v))*cos(2.0*v+sin(u))
			var fine: float = sin(13.0*u+2.0*cos(7.0*v))*cos(11.0*v)
			var value: float = clampf(0.83+0.14*(grain-0.5)+blotch*0.07+fine*0.035,0.0,1.0)
			if paved:
				var fissure: float = absf(sin(2.0*u+1.4*sin(3.0*v)+0.35*cos(9.0*v)))
				value = clampf(0.85+0.25*(grain-0.5)+0.06*blotch-0.24*(1.0-smoothstep(0.015,0.065,fissure)),0.0,1.0)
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
