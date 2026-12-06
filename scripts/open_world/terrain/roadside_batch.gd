extends RefCounted
## Static nonvehicle fixtures only. Rebuild after LOD changes; chunk owns all
## batches and sources. No collision, camera, or vehicle nodes are modified.
static func locally_visible(part:Node3D,chunk:Node3D)->bool:
	var node:Node=part
	while node!=chunk:
		if node==null:return false
		if node is Node3D and not node.visible:return false
		node=node.get_parent()
	return true

static func restore(chunk:Node3D)->void:
	for part in chunk.get_meta("c7_roadside_sources",[]):
		if is_instance_valid(part):part.show()
	for batch in chunk.get_meta("c7_roadside_batches",[]):
		if is_instance_valid(batch):batch.free()
	chunk.remove_meta("c7_roadside_sources")
	chunk.remove_meta("c7_roadside_batches")

static func prepare(chunk:Node3D)->void:
	restore(chunk)
	var groups:Dictionary={}
	for prop in chunk.get_children():
		if not prop is Node3D or not prop.has_meta("roadside_prop") or not prop.visible:continue
		if prop.has_meta("authored_vehicle"):continue
		for part in prop.find_children("*","MeshInstance3D",true,false):
			if not locally_visible(part,chunk) or part.mesh==null or part.mesh.get_surface_count()!=1:continue
			if part.get_script()!=null or part.get_child_count()!=0 or part.skin!=null or part.material_overlay!=null or part.transparency!=0.0:continue
			var mat:=part.get_active_material(0) as StandardMaterial3D
			if mat==null or mat.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED or mat.uv2_triplanar or (mat.uv1_triplanar and not mat.uv1_world_triplanar):continue
			var key:Array=[part.mesh,mat,part.cast_shadow,part.layers]
			if not groups.has(key):groups[key]=[]
			groups[key].append(part)
	var sources:Array[MeshInstance3D]=[]
	var batches:Array[MultiMeshInstance3D]=[]
	for key in groups:
		var parts:Array=groups[key]
		if parts.size()<2:continue
		var mm:=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.mesh=key[0]
		mm.instance_count=parts.size()
		var bounds:=AABB()
		var transforms:Array[Transform3D]=[]
		var refs:Array[MeshInstance3D]=[]
		for i in range(parts.size()):
			var part:MeshInstance3D=parts[i]
			var local:Transform3D=chunk.global_transform.affine_inverse()*part.global_transform
			mm.set_instance_transform(i,local)
			transforms.append(local)
			refs.append(part)
			var box:AABB=local*mm.mesh.get_aabb()
			bounds=box if i==0 else bounds.merge(box)
		mm.custom_aabb=bounds
		var batch:=MultiMeshInstance3D.new()
		batch.name="C7RoadsideBatch"
		batch.multimesh=mm
		batch.material_override=key[1]
		batch.cast_shadow=key[2]
		batch.layers=key[3]
		batch.set_meta("c7_roadside_parts",refs)
		batch.set_meta("c7_roadside_transforms",transforms)
		chunk.add_child(batch,true)
		batches.append(batch)
		for part in parts:
			sources.append(part)
			part.hide()
	chunk.set_meta("c7_roadside_sources",sources)
	chunk.set_meta("c7_roadside_batches",batches)
