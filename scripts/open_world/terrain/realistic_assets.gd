extends RefCounted
## Original photographic CC0 models. Preserve authored normals, texture UVs,
## hierarchy and PBR maps. Use shared imported mesh/material resources.
const ROOT = "res://assets/models/realistic_cc0/"
const KEYS: Array[String] = ["covered_car","street_lamp_01","metal_trash_can","wooden_table_02","painted_wooden_chair_02"]
const MAX_TRIANGLES: int = 65000
const MAX_SURFACES: int = 24
static var scenes: Dictionary = {}
static var metrics: Dictionary = {}
static var materials: Dictionary = {}
static var mesh_counts: Dictionary = {}

static func scene(key: String) -> PackedScene:
	if scenes.has(key): return scenes[key]
	var path: String = ROOT+key+"/model.gltf"
	if not KEYS.has(key) or not ResourceLoader.exists(path): return null
	var packed = load(path) as PackedScene
	if packed!=null: scenes[key] = packed
	return packed

static func parts(node: Node3D) -> Array[Node]:
	var result: Array[Node] = node.find_children("*","MeshInstance3D",true,false)
	if node is MeshInstance3D: result.push_front(node)
	return result

static func counts_for(mesh: Mesh) -> Vector2i:
	if mesh_counts.has(mesh): return mesh_counts[mesh]
	var count: int = 0
	for i in range(mesh.get_surface_count()):
		if mesh is ArrayMesh:
			var indexed: int = mesh.surface_get_array_index_len(i)
			count += (indexed if indexed>0 else mesh.surface_get_array_len(i))/3
		else:
			var arrays: Array = mesh.surface_get_arrays(i)
			if arrays[Mesh.ARRAY_INDEX]!=null and arrays[Mesh.ARRAY_INDEX].size()>0: count += arrays[Mesh.ARRAY_INDEX].size()/3
			elif arrays[Mesh.ARRAY_VERTEX]!=null: count += arrays[Mesh.ARRAY_VERTEX].size()/3
	var value := Vector2i(count,mesh.get_surface_count())
	mesh_counts[mesh] = value
	return value

static func inspect(source: Node3D,pivot: Node3D) -> Dictionary:
	var bounds := AABB()
	var found: bool = false
	var triangles: int = 0
	var surfaces: int = 0
	for item in parts(source):
		var part := item as MeshInstance3D
		if part.mesh==null: continue
		var box: AABB = pivot.global_transform.affine_inverse()*part.global_transform*part.get_aabb()
		bounds = bounds.merge(box) if found else box
		found = true
		var counts: Vector2i = counts_for(part.mesh)
		triangles += counts.x
		surfaces += counts.y
	return {"bounds":bounds,"triangles":triangles,"surfaces":surfaces,"valid":found and triangles>0 and triangles<=MAX_TRIANGLES and surfaces<=MAX_SURFACES and minf(bounds.size.x,minf(bounds.size.y,bounds.size.z))>0.001}

static func fit(parent: Node3D,key: String,size: Vector3,yaw: float=0.0,centered: bool=false,preserve_aspect: bool=false) -> Node3D:
	var packed: PackedScene = scene(key)
	if packed==null: return null
	var pivot := Node3D.new()
	parent.add_child(pivot)
	var source := packed.instantiate() as Node3D
	if source==null:
		pivot.free()
		return null
	pivot.add_child(source)
	source.rotation.y += yaw
	var report: Dictionary = inspect(source,pivot)
	if not report.valid:
		pivot.free()
		return null
	var bounds: AABB = report.bounds
	if key=="covered_car" and bounds.size.x>bounds.size.z:
		source.rotation.y += PI*0.5
		report = inspect(source,pivot)
		bounds = report.bounds
	var factor: Vector3 = size/bounds.size
	if preserve_aspect: factor = Vector3.ONE*minf(factor.x,minf(factor.y,factor.z))
	pivot.scale = factor
	pivot.position = -bounds.get_center()*factor if centered else -Vector3(bounds.get_center().x,bounds.position.y,bounds.get_center().z)*factor
	for item in parts(source):
		var part := item as MeshInstance3D
		if part.mesh==null: continue
		for i in range(part.mesh.get_surface_count()):
			var original = part.get_active_material(i)
			if not original is StandardMaterial3D: continue
			if not materials.has(original):
				var mat = original.duplicate() as StandardMaterial3D
				mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
				mat.albedo_color *= Color(0.91,0.92,0.89)
				mat.roughness = maxf(mat.roughness,0.55)
				materials[original] = mat
			part.set_surface_override_material(i,materials[original])
	pivot.set_meta("realistic_asset",key)
	pivot.set_meta("triangles",report.triangles)
	pivot.set_meta("surfaces",report.surfaces)
	metrics[key] = {"triangles":report.triangles,"surfaces":report.surfaces}
	return pivot
