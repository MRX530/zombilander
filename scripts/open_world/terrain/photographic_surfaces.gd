extends RefCounted
## Nine shared, original photographic maps. Ensure mipmaps even if an editor
## imported these JPGs as 2D. No per-chunk textures or additional geometry.
const ROOT = "res://assets/textures/terrain_cc0/"
const KINDS: Array[String] = ["grass","ground","asphalt"]
const MAPS: Array[String] = ["albedo","normal","roughness"]
static var textures: Dictionary = {}
static var initialized: bool = false
static var architecture_maps: Dictionary = {}
static var architecture_materials: Dictionary = {}

static func prepare() -> void:
	if initialized: return
	initialized = true
	for kind in KINDS:
		for map_name in MAPS:
			var path: String = ROOT+kind+"/"+map_name+".jpg"
			if not ResourceLoader.exists(path): continue
			var imported = load(path) as Texture2D
			if imported==null: continue
			var img: Image = imported.get_image()
			if img==null or img.is_empty(): continue
			if not img.has_mipmaps():
				if img.is_compressed() and img.decompress()!=OK: continue
				img.generate_mipmaps(map_name=="normal")
				textures[kind+"_"+map_name] = ImageTexture.create_from_image(img)
			else:
				textures[kind+"_"+map_name] = imported

static func complete() -> bool:
	prepare()
	return textures.size()==KINDS.size()*MAPS.size()

## Architecture maps are loaded on demand; the nine ground maps and their
## completeness checks remain separate. One shared texture per source file.
static func architecture_texture(kind: String,map_name: String) -> Texture2D:
	var key: String = kind+"_"+map_name
	if architecture_maps.has(key): return architecture_maps[key] as Texture2D
	var path: String = ROOT+kind+"/"+map_name+".jpg"
	if not ResourceLoader.exists(path): return null
	var imported = load(path) as Texture2D
	if imported==null: return null
	var img: Image = imported.get_image()
	if img==null or img.is_empty(): return null
	if not img.has_mipmaps():
		if img.is_compressed() and img.decompress()!=OK: return null
		img.generate_mipmaps(map_name=="normal")
		architecture_maps[key] = ImageTexture.create_from_image(img)
	else: architecture_maps[key] = imported
	return architecture_maps[key]

static func architecture(kind: String,tint: Color,repeat_metres: float = 2.0) -> StandardMaterial3D:
	var key: Array = [kind,tint,repeat_metres]
	if architecture_materials.has(key): return architecture_materials[key] as StandardMaterial3D
	var albedo: Texture2D = architecture_texture(kind,"albedo")
	if albedo==null: return null
	var mat = StandardMaterial3D.new()
	mat.albedo_texture = albedo
	mat.albedo_color = tint
	mat.roughness = 0.94
	mat.metallic_specular = 0.12
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3.ONE/maxf(repeat_metres,0.2)
	var normal: Texture2D = architecture_texture(kind,"normal")
	if normal!=null:
		mat.normal_enabled = true
		mat.normal_texture = normal
		mat.normal_scale = 0.32
	var rough: Texture2D = architecture_texture(kind,"roughness")
	if rough!=null: mat.roughness_texture = rough
	architecture_materials[key] = mat
	return mat

static func bind(material: ShaderMaterial) -> void:
	prepare()
	material.set_shader_parameter("authored_surfaces",complete())
	for key in textures:
		material.set_shader_parameter(key,textures[key])
