extends RefCounted
## Immutable public ground only. Original positions, UVs, normals and order
## are copied verbatim. No private courts, colliders, roofs or LOD props.
static func mesh_for(material:Material,vertices:PackedVector3Array,uv:PackedVector2Array)->ArrayMesh:
	var normals:=PackedVector3Array()
	normals.resize(vertices.size())
	normals.fill(Vector3.UP)
	var arrays:Array=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_TEX_UV]=uv
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.surface_set_material(0,material)
	return mesh

static func add_source(chunk:Node3D,material:Material,vertices:PackedVector3Array,uv:PackedVector2Array)->void:
	var node:=MeshInstance3D.new()
	node.mesh=mesh_for(material,vertices,uv)
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.set_meta("c7_town_surface_source",true)
	# CPU arrays preserve the original data without GPU readback.
	node.set_meta("c7_town_vertices",vertices)
	node.set_meta("c7_town_uv",uv)
	chunk.add_child(node)

static func set_enabled(chunk:Node3D,enabled:bool)->void:
	for batch in chunk.get_meta("c7_town_surface_batches",[]):
		if not is_instance_valid(batch):continue
		batch.visible=enabled
		for source in batch.get_meta("c7_town_sources",[]):
			if is_instance_valid(source):source.visible=not enabled

static func prepare(chunk:Node3D)->void:
	if chunk.has_meta("c7_town_surface_batches"):return
	var start:=Time.get_ticks_usec()
	var groups:Dictionary={}
	for child in chunk.get_children():
		if not child.has_meta("c7_town_surface_source"):continue
		var material:Material=child.mesh.surface_get_material(0)
		if not groups.has(material):groups[material]=[]
		groups[material].append(child)
	var batches:Array[MeshInstance3D]=[]
	for material in groups:
		var sources:Array=groups[material]
		if sources.size()<2:continue
		var vertices:=PackedVector3Array()
		var uv:=PackedVector2Array()
		for source in sources:
			vertices.append_array(source.get_meta("c7_town_vertices"))
			uv.append_array(source.get_meta("c7_town_uv"))
		var batch:=MeshInstance3D.new()
		batch.name="C7TownSurfaceBatch"
		batch.mesh=mesh_for(material,vertices,uv)
		batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		batch.set_meta("c7_town_sources",sources)
		batch.set_meta("c7_town_vertices",vertices)
		batch.set_meta("c7_town_uv",uv)
		chunk.add_child(batch,true)
		batches.append(batch)
	chunk.set_meta("c7_town_surface_batches",batches)
	set_enabled(chunk,true)
	chunk.set_meta("c7_town_batch_usec",Time.get_ticks_usec()-start)
