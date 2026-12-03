extends RefCounted
## Original CC0 textured assets, normalized to grounded unit bounds once.
## Unit meshes can be fitted to descriptor dimensions without changing physics.
const PATHS = {
	"tree":"res://assets/models/nature_cc0/glTF/CommonTree_5.gltf",
	"pine":"res://assets/models/nature_cc0/glTF/Pine_5.gltf",
	"roof":"res://assets/models/scenery_cc0/village/glTF/Roof_RoundTiles_6x6.gltf",
	"fence":"res://assets/models/scenery_cc0/village/glTF/Prop_WoodenFence_Single.gltf",
	"crate":"res://assets/models/scenery_cc0/village/glTF/Prop_Crate.gltf",
	"vine":"res://assets/models/scenery_cc0/village/glTF/Prop_Vine1.gltf",
	"trash":"res://assets/models/scenery_cc0/urban/Environment/glTF/TrashBag_1.gltf",
	"pallet":"res://assets/models/scenery_cc0/urban/Environment/glTF/Pallet_Broken.gltf",
	"cinder":"res://assets/models/scenery_cc0/urban/Environment/glTF/CinderBlock.gltf",
	"tires":"res://assets/models/scenery_cc0/urban/Environment/glTF/Wheels_Stack.gltf"
}
static var library: Dictionary = {}
static var leaf_materials: Dictionary = {}

static func green_leaves(original: StandardMaterial3D,tone: Color) -> Material:
	if original.albedo_texture==null: return original
	var key: Array = [original.albedo_texture,tone]
	if not leaf_materials.has(key):
		var mat = ShaderMaterial.new()
		mat.shader = preload("res://shaders/open_world_leaf_tint.gdshader")
		mat.set_shader_parameter("leaf_atlas",original.albedo_texture)
		mat.set_shader_parameter("leaf_tone",tone)
		leaf_materials[key] = mat
	return leaf_materials[key]

static func mesh_for(key: String) -> ArrayMesh:
	if library.has(key): return library[key] as ArrayMesh
	var path: String = PATHS.get(key,"")
	if path.is_empty() or not ResourceLoader.exists(path): return null
	var packed = load(path) as PackedScene
	if packed==null: return null
	var node = packed.instantiate()
	var pieces: Array[Node] = node.find_children("*","MeshInstance3D",true,false)
	if node is MeshInstance3D: pieces.push_front(node)
	var result: ArrayMesh
	if pieces.size()==1:
		var piece = pieces[0] as MeshInstance3D
		var source: Mesh = piece.mesh
		if source!=null:
			var bounds: AABB = source.get_aabb()
			if bounds.size.y>0.001:
				var center = Vector3(bounds.get_center().x,bounds.position.y,bounds.get_center().z)
				var factor: float = 1.0/bounds.size.y
				result = ArrayMesh.new()
				for i in range(source.get_surface_count()):
					var arrays: Array = source.surface_get_arrays(i)
					var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
					for j in range(verts.size()):
						verts[j] = (verts[j]-center)*factor
						if key=="tree":
							var spread: float = lerpf(1.0,1.42,smoothstep(0.15,0.55,verts[j].y))
							verts[j].x *= spread
							verts[j].z *= spread
					arrays[Mesh.ARRAY_VERTEX] = verts
					result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
					var original = piece.get_active_material(i)
					if original is StandardMaterial3D:
						var mat = original.duplicate() as StandardMaterial3D
						mat.roughness = maxf(mat.roughness,0.85)
						mat.metallic_specular = 0.16
						if key in ["tree","pine"] and String(original.resource_name).to_lower().contains("leaves"):
							result.surface_set_material(i,green_leaves(mat,Color("#6c8144") if key=="tree" else Color("#405c3d")))
							if key=="tree": add_crown_cards(result,green_leaves(mat,Color("#708747")))
						else: result.surface_set_material(i,mat)
	node.free()
	if result!=null and result.get_surface_count()>0: library[key] = result
	return result

## 140 textured leaf cards fill canopy volume without a solid sphere.
static func add_crown_cards(mesh: ArrayMesh,material: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(material)
	var rng := RandomNumberGenerator.new()
	rng.seed = 14023
	for i in range(140):
		var angle: float = float(i%10)*TAU/10.0+rng.randf_range(-0.36,0.36)
		var radius: float = rng.randf_range(0.05,0.33)
		var h: float = rng.randf_range(0.49,0.88)-radius*0.32
		var p := Vector3(cos(angle)*radius,h,sin(angle)*radius)
		var spin: float = rng.randf_range(0.0,TAU)
		var right := Vector3(cos(spin),0,sin(spin))*rng.randf_range(0.080,0.125)
		var across := Vector3(-sin(spin),rng.randf_range(0.25,1.2),cos(spin)).normalized()*rng.randf_range(0.075,0.115)
		var corners: Array[Vector3] = [p-right-across,p+right-across,p+right+across,p-right+across]
		var uv: Array[Vector2] = [Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,1)]
		var normal: Vector3 = (p-Vector3(0,0.52,0)).normalized()
		for k in [0,1,2,0,2,3]:
			st.set_normal(normal)
			st.set_uv(uv[k])
			st.add_vertex(corners[k])
	st.index()
	st.commit(mesh)

static func fit(key: String,dimensions: Vector3) -> MeshInstance3D:
	var mesh: ArrayMesh = mesh_for(key)
	if mesh==null: return null
	var node = MeshInstance3D.new()
	node.mesh = mesh
	var bounds: Vector3 = mesh.get_aabb().size
	node.scale = dimensions/Vector3(maxf(bounds.x,0.001),maxf(bounds.y,0.001),maxf(bounds.z,0.001))
	return node

static func complete() -> bool:
	for key in PATHS:
		if mesh_for(key)==null: return false
	return true
