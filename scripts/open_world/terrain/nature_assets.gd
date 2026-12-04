extends RefCounted
## Imported Quaternius meshes are normalized once and reused by all chunks.
## No imported nodes, physics bodies, scripts or changes to saved IDs.
const Scenery = preload("res://scripts/open_world/terrain/scenery_assets.gd")
const ROOT = "res://assets/models/nature_cc0/glTF/"
const NAMES: Array[String] = ["Grass_Common_Short","Grass_Wispy_Short","Fern_1","Bush_Common","Rock_Medium_1"]
static var library: Dictionary = {}
static var prepared: bool = false

static func prepare() -> void:
	if prepared: return
	prepared = true
	var heights: Array[float] = [0.76,0.72,0.65,1.0,0.55]
	for i in range(NAMES.size()):
		var path: String = ROOT+NAMES[i]+".gltf"
		if not ResourceLoader.exists(path): continue
		var packed = load(path) as PackedScene
		if packed==null: continue
		var node = packed.instantiate()
		var pieces: Array[Node] = node.find_children("*","MeshInstance3D",true,false)
		if node is MeshInstance3D: pieces.push_front(node)
		if pieces.size()==1:
			var piece = pieces[0] as MeshInstance3D
			var source: Mesh = piece.mesh
			if source!=null and source.get_surface_count()==1:
				var arrays: Array = source.surface_get_arrays(0)
				var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				var bounds: AABB = source.get_aabb()
				if bounds.size.y>0.001 and not verts.is_empty():
					var center = Vector3(bounds.get_center().x,bounds.position.y,bounds.get_center().z)
					var scale_value: float = heights[i]/bounds.size.y
					for j in range(verts.size()): verts[j] = (verts[j]-center)*scale_value
					arrays[Mesh.ARRAY_VERTEX] = verts
					var mesh = ArrayMesh.new()
					mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
					var original = piece.get_active_material(0)
					if original is StandardMaterial3D:
						var mat = original.duplicate() as StandardMaterial3D
						mat.roughness = 0.96
						mat.metallic_specular = 0.12
						mat.cull_mode = BaseMaterial3D.CULL_DISABLED
						# Keep authored texture and vertex color; no flat color override.
						mat.vertex_color_use_as_albedo = true
						if NAMES[i]=="Bush_Common":
							mesh.surface_set_material(0,Scenery.green_leaves(mat,Color("#526a3c")))
						else: mesh.surface_set_material(0,mat)
						library[NAMES[i]] = mesh
		node.free()

static func mesh_for(name: String) -> ArrayMesh:
	prepare()
	return library.get(name) as ArrayMesh

static func complete() -> bool:
	prepare()
	return library.size()==NAMES.size()
