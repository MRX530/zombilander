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
	prepare_scale_cluster(chunk)

static func set_far(chunk: Node3D,far: bool) -> void:
	for node in chunk.get_meta("building_cluster_originals",[]): node.visible = not far
	for node in chunk.get_meta("building_cluster_batches",[]): node.visible = far
	set_scale_cluster(chunk,far)

# Second-level instancing of compatible scale-assembly pieces. Keep local
# originals and their batches for camera cutaway; never group roof geometry,
# collision bodies, hidden pieces or animated descendants.
static func prepare_scale_cluster(chunk:Node3D)->void:
	var groups:Dictionary={}
	for building in chunk.get_children():
		if not building.has_meta("building_id") or not building.has_method("static_batch_candidate"):continue
		for part in building.get_children():
			var mesh:Mesh
			var material:Material
			var transforms:Array[Transform3D]=[]
			if part is MeshInstance3D and building.static_batch_candidate(part):
				mesh=part.mesh
				material=part.material_override
				transforms.append(building.transform*part.transform)
			elif part is MultiMeshInstance3D and part.visible and part.has_meta("c7_source_transforms"):
				mesh=part.multimesh.mesh
				material=part.material_override
				for original in part.get_meta("c7_source_transforms"):
					transforms.append(building.transform*part.transform*original)
			else:continue
			var key:Array=[mesh,material,part.cast_shadow,part.layers]
			if not groups.has(key):groups[key]={"nodes":[],"transforms":[],"owners":[]}
			groups[key].nodes.append(part)
			groups[key].transforms.append_array(transforms)
			if not groups[key].owners.has(building):groups[key].owners.append(building)
	var sources:Array[Node3D]=[]
	var batches:Array[MultiMeshInstance3D]=[]
	var instances:int=0
	for key in groups:
		var group:Dictionary=groups[key]
		if group.owners.size()<2:continue
		var mm:=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.mesh=key[0]
		mm.instance_count=group.transforms.size()
		var bounds:=AABB()
		for i in range(mm.instance_count):
			var transform:Transform3D=group.transforms[i]
			mm.set_instance_transform(i,transform)
			var box:AABB=transform*mm.mesh.get_aabb()
			bounds=box if i==0 else bounds.merge(box)
		mm.custom_aabb=bounds
		var batch:=MultiMeshInstance3D.new()
		batch.name="ScaleClusterBatch"
		batch.multimesh=mm
		batch.material_override=key[1]
		batch.cast_shadow=key[2]
		batch.layers=key[3]
		batch.hide()
		chunk.add_child(batch)
		for part in group.nodes:
			part.set_meta("c7_cluster_member",true)
			sources.append(part)
		batches.append(batch)
		instances+=mm.instance_count
	chunk.set_meta("c7_scale_cluster_sources",sources)
	chunk.set_meta("c7_scale_cluster_batches",batches)
	chunk.set_meta("c7_scale_cluster_instances",instances)

static func set_scale_cluster(chunk:Node3D,enabled:bool)->void:
	for node in chunk.get_meta("c7_scale_cluster_sources",[]):node.visible=not enabled
	for node in chunk.get_meta("c7_scale_cluster_batches",[]):node.visible=enabled
