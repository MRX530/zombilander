extends RefCounted
static func prepare(chunk: Node3D) -> void:
	var groups: Dictionary = {}
	var originals: Array[Node3D] = []
	for building in chunk.get_children():
		if not building.has_meta("building_id") or not "details" in building: continue
		for part in building.get_children():
			# Only query typed detail arrays with compatible node types.
			if part is MeshInstance3D:
				if part in building.details: continue
			elif part is MultiMeshInstance3D:
				if part in building.detail_batches: continue
			else: continue
			var mesh: Mesh
			var material: Material
			var shadow: int
			var transforms: Array[Transform3D] = []
			if part is MeshInstance3D and part.mesh!=null and part.material_override!=null:
				mesh = part.mesh
				material = part.material_override
				shadow = part.cast_shadow
				transforms.append(building.transform*part.transform)
			elif part is MultiMeshInstance3D and part.multimesh!=null and part.material_override!=null:
				mesh = part.multimesh.mesh
				material = part.material_override
				shadow = part.cast_shadow
				for i in range(part.multimesh.instance_count):
					transforms.append(building.transform*part.transform*part.multimesh.get_instance_transform(i))
			else: continue
			var key: Array = [mesh,material,shadow]
			if not groups.has(key): groups[key] = {"transforms":[],"nodes":[]}
			groups[key].transforms.append_array(transforms)
			groups[key].nodes.append(part)
	var batches: Array[MultiMeshInstance3D] = []
	for key in groups:
		var group: Dictionary = groups[key]
		if group.nodes.size()<2: continue
		var mm = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = key[0]
		mm.instance_count = group.transforms.size()
		for i in range(mm.instance_count): mm.set_instance_transform(i,group.transforms[i])
		var batch = MultiMeshInstance3D.new()
		batch.multimesh = mm
		batch.material_override = key[1]
		batch.cast_shadow = key[2]
		batch.hide()
		chunk.add_child(batch)
		batches.append(batch)
		originals.append_array(group.nodes)
	chunk.set_meta("building_cluster_originals",originals)
	chunk.set_meta("building_cluster_batches",batches)

static func set_far(chunk: Node3D,far: bool) -> void:
	for node in chunk.get_meta("building_cluster_originals",[]): node.visible = not far
	for node in chunk.get_meta("building_cluster_batches",[]): node.visible = far
