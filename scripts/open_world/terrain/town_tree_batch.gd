extends RefCounted
## Only immutable town trees with identical near/far resources. Original
## mesh and shader are reused; individual cutaway compacts visible instances.
static func prepare(chunk:Node3D)->void:
	var groups:Dictionary={}
	for child in chunk.get_children():
		if not child is MeshInstance3D or not child.has_meta("c7_town_tree") or not child.visible:continue
		if child.mesh==null or child.get_meta("near_mesh")!=child.get_meta("far_mesh") or child.mesh!=child.get_meta("near_mesh"):continue
		var key:Array=[child.mesh,child.material_override,child.cast_shadow,child.layers]
		if not groups.has(key):groups[key]=[]
		groups[key].append(child)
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
		for i in range(parts.size()):
			var part:MeshInstance3D=parts[i]
			mm.set_instance_transform(i,part.transform)
			transforms.append(part.transform)
			var box:AABB=part.transform*part.get_aabb()
			bounds=box if i==0 else bounds.merge(box)
		mm.custom_aabb=bounds
		var node:=MultiMeshInstance3D.new()
		node.name="C7TownTreeBatch"
		node.multimesh=mm
		node.material_override=key[1]
		node.cast_shadow=key[2]
		node.layers=key[3]
		node.set_meta("c7_town_tree_batch",true)
		node.set_meta("c7_tree_sources",parts)
		node.set_meta("camera_tree_transforms",transforms)
		chunk.add_child(node,true)
		batches.append(node)
	chunk.set_meta("c7_town_tree_batches",batches)
	set_enabled(chunk,true)

static func set_enabled(chunk:Node3D,enabled:bool)->void:
	for batch in chunk.get_meta("c7_town_tree_batches",[]):
		restore_instances(batch)
		batch.visible=enabled
		for part in batch.get_meta("c7_tree_sources"):
			part.visible=not enabled

static func restore_instances(batch:MultiMeshInstance3D)->void:
	var transforms:Array=batch.get_meta("camera_tree_transforms")
	for i in range(transforms.size()):
		batch.multimesh.set_instance_transform(i,transforms[i])
	batch.multimesh.visible_instance_count=-1

static func cutaway(batch:MultiMeshInstance3D,start:Vector3,target:Vector3)->int:
	var inv:Transform3D=batch.global_transform.affine_inverse()
	var a:Vector3=inv*start
	var b:Vector3=inv*target
	var bounds:AABB=batch.multimesh.mesh.get_aabb().grow(.12)
	var transforms:Array=batch.get_meta("camera_tree_transforms")
	var kept:Array[Transform3D]=[]
	for original in transforms:
		var local:Transform3D=original.affine_inverse()
		if bounds.intersects_segment(local*a,local*b)==null:kept.append(original)
	if kept.size()==transforms.size():return 0
	for i in range(kept.size()):
		batch.multimesh.set_instance_transform(i,kept[i])
	batch.multimesh.visible_instance_count=kept.size()
	return transforms.size()-kept.size()
