extends RefCounted
# Shared seamless, grayscale surface textures. Base colors remain editable and
# the material stays StandardMaterial3D so occlusion fading is compatible.
static var textures: Dictionary = {}
static var normals: Dictionary = {}
static func surface(kind: String, tint: Color, scale_value: Vector3 = Vector3.ONE) -> StandardMaterial3D:
	if not textures.has(kind):
		build_texture(kind)
	var mat = StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.albedo_texture = textures[kind]
	mat.normal_enabled = true
	mat.normal_texture = normals[kind]
	mat.normal_scale = 0.38 if kind=="metal" else 0.62
	mat.roughness = 0.72 if kind=="metal" else 0.94
	mat.metallic = 0.28 if kind=="metal" else 0.0
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = scale_value
	return mat

static func build_texture(kind: String) -> void:
	var image = Image.create(128,128,false,Image.FORMAT_RGB8)
	var height = Image.create(128,128,false,Image.FORMAT_RGB8)
	var noise = FastNoiseLite.new()
	noise.seed = 4173
	noise.frequency = 0.055
	for y in range(128):
		for x in range(128):
			# Sample on a torus to avoid visible texture seams.
			var u = TAU*float(x)/128.0
			var v = TAU*float(y)/128.0
			var broad = noise.get_noise_3d(cos(u)*35.0,sin(u)*35.0,cos(v)*30.0+sin(v)*17.0)
			var fine = sin(u*41.0+v*23.0)*sin(v*37.0-u*19.0)
			var value = 0.87+broad*0.14+fine*0.035
			if kind=="wood":
				value += sin(u*22.0+sin(v*2.0)*1.9+broad*3.0)*0.065
			elif kind=="metal":
				value += sin(u*11.0+v*3.0)*0.035
			elif kind=="fabric":
				value += sin(u*32.0)*sin(v*32.0)*0.075
			else:
				value += fine*0.045
			value = clampf(value,0.55,1.0)
			image.set_pixel(x,y,Color(value,value,value))
			height.set_pixel(x,y,Color(value,value,value))
	image.generate_mipmaps()
	height.bump_map_to_normal_map(2.1)
	height.generate_mipmaps()
	textures[kind] = ImageTexture.create_from_image(image)
	normals[kind] = ImageTexture.create_from_image(height)
