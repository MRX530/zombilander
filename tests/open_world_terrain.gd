extends SceneTree
const HeightField = preload("res://scripts/open_world/terrain/height_field.gd")
const Builder = preload("res://scripts/open_world/terrain/chunk_mesh.gd")
const TerrainChunk = preload("res://scripts/open_world/terrain/terrain_chunk.gd")
const Surfaces = preload("res://scripts/open_world/terrain/surface_library.gd")
const Photo = preload("res://scripts/open_world/terrain/photographic_surfaces.gd")
var checks: int = 0
var failures: int = 0
func check(ok: bool,label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+label)
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	if OS.get_environment("REQUIRE_PHOTO_SURFACES")=="1":
		check(Photo.complete(),"all nine photographic maps loaded")
		for key in Photo.textures:
			var map: Texture2D = Photo.textures[key]
			check(map.get_width()==1024 and map.get_height()==1024,"1K map "+key)
			check(map.get_image().has_mipmaps(),"mipmapped map "+key)
		check(bool(TerrainChunk.biome_material().get_shader_parameter("authored_surfaces")),"photographic maps bound to shared material")
	var soil: Texture2D = Surfaces.tile("soil")
	check(soil.get_width()==256 and soil.get_height()==256 and soil==Surfaces.tile("soil"),"shared 256px material texture")
	check(soil.get_image().has_mipmaps(),"terrain textures have mipmaps")
	var asphalt: Texture2D = Surfaces.tile("asphalt")
	check(asphalt.get_image().has_mipmaps() and asphalt==Surfaces.tile("asphalt"),"shared baked road damage")
	check(Surfaces.tile("wood").get_image().has_mipmaps(),"shared weathered wood tile")
	var field = HeightField.new(194)
	var a: Dictionary = Builder.build(field,Vector2i(-1,-1))
	var east: Dictionary = Builder.build(field,Vector2i(0,-1))
	var south: Dictionary = Builder.build(field,Vector2i(-1,0))
	var verts: PackedVector3Array = a.arrays[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = a.arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = a.arrays[Mesh.ARRAY_INDEX]
	var w: int = Builder.SEGMENTS+1
	check(verts.size()==289 and indices.size()==1536,"fixed mesh budget")
	var tangents: PackedFloat32Array = a.arrays[Mesh.ARRAY_TANGENT]
	check(tangents.size()==verts.size()*4,"tangent basis for every terrain vertex")
	for i in range(verts.size()):
		var t = Vector3(tangents[i*4],tangents[i*4+1],tangents[i*4+2])
		check(absf(t.dot(norms[i]))<0.001 and absf(t.length()-1.0)<0.001,"orthogonal normal-map basis")
	check(a.arrays==Builder.build(HeightField.new(194),Vector2i(-1,-1)).arrays,"same seed geometry")
	check(a.arrays!=Builder.build(HeightField.new(195),Vector2i(-1,-1)).arrays,"different seed geometry")
	var borders_ok: bool = true
	for i in range(w):
		var e: int = i*w+w-1
		var s: int = (w-1)*w+i
		var east_v: Vector3 = east.arrays[Mesh.ARRAY_VERTEX][i*w]
		var south_v: Vector3 = south.arrays[Mesh.ARRAY_VERTEX][i]
		var east_n: Vector3 = east.arrays[Mesh.ARRAY_NORMAL][i*w]
		var south_n: Vector3 = south.arrays[Mesh.ARRAY_NORMAL][i]
		if not is_equal_approx(verts[e].y,east_v.y) or not is_equal_approx(verts[s].y,south_v.y):
			borders_ok = false
		if not norms[e].is_equal_approx(east_n) or not norms[s].is_equal_approx(south_n):
			borders_ok = false
	check(borders_ok,"shared edge heights and normals across negative coordinates")
	var auv: PackedVector2Array = a.arrays[Mesh.ARRAY_TEX_UV]
	var euv: PackedVector2Array = east.arrays[Mesh.ARRAY_TEX_UV]
	for i in range(w):
		check(is_equal_approx(absf(auv[i*w+w-1].x-euv[i*w].x),4.0),"macro texture wraps at four chunks")
	var valid: bool = true
	for i in range(indices.size()):
		if indices[i]<0 or indices[i]>=verts.size(): valid = false
	for i in range(0,indices.size(),3):
		var p: Vector3 = verts[indices[i]]
		var q: Vector3 = verts[indices[i+1]]
		var r: Vector3 = verts[indices[i+2]]
		if (q-p).cross(r-p).y>=0.0: valid = false
	check(valid,"valid clockwise terrain triangles")
	var faces: PackedVector3Array = Builder.collision_faces(a)
	check(faces.size()==indices.size() and faces[0]==verts[indices[0]],"collision geometry matches render")
	var node = TerrainChunk.new()
	root.add_child(node)
	node.setup(a)
	check(node.position==Vector3(-32,0,-32),"chunk local origin")
	check(node.get_child(0) is MeshInstance3D and node.get_child(1) is StaticBody3D,"visual and physics adapters")
	for i in range(4): await physics_frame
	var query = PhysicsRayQueryParameters3D.create(Vector3(-16,12,-16),Vector3(-16,-12,-16))
	var hit: Dictionary = node.get_world_3d().direct_space_state.intersect_ray(query)
	check(not hit.is_empty() and absf(hit.position.y-field.height_at(-16,-16))<0.05,"real terrain collision")
	node.queue_free()
	await process_frame
	print("Open world terrain: %d checks, %d failures" % [checks,failures])
	quit(0 if failures==0 else 1)
