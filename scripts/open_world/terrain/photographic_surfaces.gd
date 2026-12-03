extends RefCounted
## Nine shared, original photographic maps. Ensure mipmaps even if an editor
## imported these JPGs as 2D. No per-chunk textures or additional geometry.
const ROOT = "res://assets/textures/terrain_cc0/"
const KINDS: Array[String] = ["grass","ground","asphalt"]
const MAPS: Array[String] = ["albedo","normal","roughness"]
static var textures: Dictionary = {}
static var initialized: bool = false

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

static func bind(material: ShaderMaterial) -> void:
	prepare()
	material.set_shader_parameter("authored_surfaces",complete())
	for key in textures:
		material.set_shader_parameter(key,textures[key])
