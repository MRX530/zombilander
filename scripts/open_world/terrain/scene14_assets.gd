extends RefCounted
## CC0 Poly Haven, 1K textures. Shared imported meshes, no extra physics.
const ROOT = "res://assets/models/scene14_cc0/"
const KEYS = ["fern_02","old_tyre","concrete_road_barrier_02"]
static var library: Dictionary = {}

static func mesh_for(key: String) -> ArrayMesh:
	if library.has(key): return library[key]
	if not KEYS.has(key): return null
	var path: String = ROOT+key+"/model.gltf"
	if not ResourceLoader.exists(path): return null
	var packed := load(path) as PackedScene
	if packed==null: return null
	var node := packed.instantiate()
	var parts: Array[Node] = node.find_children("*","MeshInstance3D",true,false)
	if node is MeshInstance3D: parts.push_front(node)
	var result: ArrayMesh
	# Fern source contains four distinct specimens; use one, not the whole sheet.
	if not parts.is_empty():
		var part := parts[0] as MeshInstance3D
		var source: Mesh = part.mesh
		if source!=null:
			var bounds: AABB = source.get_aabb()
			if bounds.size.y>0.001:
				var center := Vector3(bounds.get_center().x,bounds.position.y,bounds.get_center().z)
				var factor: float = (0.65 if key=="fern_02" else 1.0)/bounds.size.y
				result = ArrayMesh.new()
				for i in range(source.get_surface_count()):
					var arrays: Array = source.surface_get_arrays(i)
					var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
					for j in range(vertices.size()): vertices[j] = (vertices[j]-center)*factor
					arrays[Mesh.ARRAY_VERTEX] = vertices
					result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
					var mat = part.get_active_material(i)
					if mat!=null: result.surface_set_material(i,mat)
	node.free()
	if result!=null: library[key] = result
	return result

static func fit(key: String,size: Vector3) -> MeshInstance3D:
	var mesh := mesh_for(key)
	if mesh==null: return null
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.scale = size/mesh.get_aabb().size
	node.set_meta("scene14_asset",key)
	return node
