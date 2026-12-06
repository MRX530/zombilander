extends RefCounted
## Camera-only cutaway. Never disables collision or simulation. GL compatible.
const TownTreeBatch = preload("res://scripts/open_world/terrain/town_tree_batch.gd")
const Cluster = preload("res://scripts/open_world/terrain/building_cluster.gd")
var hidden: Dictionary = {}
var split: Dictionary = {}
var instances: Dictionary = {}
var compacted_trees: Dictionary = {}
var clock: float = 1.0
var last_actor: Vector3 = Vector3.INF
var last_direction: Vector3 = Vector3.INF
var last_layout: Array = []
var scans: int = 0
var skipped: int = 0
var instance_tests: int = 0
var readbacks: int = 0
var writes: int = 0

func layout_stamp(chunks: Dictionary) -> Array:
	var stamp: Array = []
	for chunk in chunks.values():
		stamp.append([chunk.get_instance_id(),chunk.position,chunk.get_meta("camera_lod_revision",0)])
	return stamp

static func follow(camera: Camera3D, actor: Vector3, offset: Vector3, delta: float) -> void:
	var desired := actor+offset
	camera.position = desired if camera.position.distance_to(desired)>5.0 else camera.position.lerp(desired,1.0-exp(-delta*14.0))
	# Keep the orthographic direction fixed, including while following.
	camera.look_at(camera.position-offset+Vector3.UP*0.5)

static func blocks(bounds: AABB, transform: Transform3D, start: Vector3, end: Vector3) -> bool:
	var inverse := transform.affine_inverse()
	return bounds.grow(0.12).intersects_segment(inverse*start,inverse*end)!=null

func clear() -> void:
	last_actor = Vector3.INF
	last_layout.clear()
	for node in hidden:
		if is_instance_valid(node): node.visible = hidden[node]
	hidden.clear()
	for node in instances:
		if not is_instance_valid(node): continue
		for index in instances[node]:
			node.multimesh.set_instance_transform(index,instances[node][index])
			writes += 1
	instances.clear()
	for batch in compacted_trees:
		if is_instance_valid(batch):
			TownTreeBatch.restore_instances(batch)
	compacted_trees.clear()
	for chunk in split:
		if is_instance_valid(chunk):
			chunk.remove_meta("camera_cluster_split")
			Cluster.set_far(chunk,true)
	split.clear()

func step(camera: Camera3D, actor: Vector3, chunks: Dictionary, delta: float) -> void:
	clock += delta
	if clock<0.10: return
	clock = 0.0
	var layout: Array = layout_stamp(chunks)
	var direction: Vector3 = camera.global_basis.z
	# An unmoved ray and unchanged static scene cannot acquire a new blocker.
	if actor.is_equal_approx(last_actor) and direction.is_equal_approx(last_direction) and layout==last_layout:
		skipped += 1
		return
	clear()
	last_actor = actor
	last_direction = direction
	last_layout = layout
	scans += 1
	var target := actor+Vector3.UP*0.85
	var start := target+camera.global_basis.z*25.0
	for chunk in chunks.values():
		if chunk.global_position.distance_to(actor)>65.0: continue
		for node in chunk.get_children():
			if node.has_meta("building_id"):
				if node.get_meta("continuous_pilot",false): continue
				if node.get_meta("walkable_forecourt",false):
					for roof in node.get_meta("forecourt_roofs",[]):
						if is_instance_valid(roof) and roof.visible and blocks(roof.get_meta("forecourt_roof_bounds",roof.get_aabb()),roof.global_transform,start,target):
							hidden[roof]=roof.visible
							roof.hide()
					continue
				if node.global_position.distance_to(actor)>32.0: continue
				# Compute the envelope from physical dimensions, independent of batching.
				var hit := false
				for shape in node.find_children("*","CollisionShape3D",true,false):
					if shape.get_meta("house_boundary",false): continue
					if shape.shape is BoxShape3D and blocks(AABB(-shape.shape.size*0.5,shape.shape.size),shape.global_transform,start,target):
						hit = true
						break
				if hit:
					if not split.has(chunk):
						Cluster.set_far(chunk,false)
						chunk.set_meta("camera_cluster_split",true)
						split[chunk] = true
					hidden[node] = node.visible
					node.hide()
			elif node is MultiMeshInstance3D and node.has_meta("c7_town_tree_batch") and node.visible:
				var removed:int=TownTreeBatch.cutaway(node,start,target)
				if removed>0:compacted_trees[node]=true
			elif node is MeshInstance3D and node.has_meta("art_tree") and node.visible:
				if blocks(node.get_aabb(),node.global_transform,start,target):
					hidden[node] = true
					node.hide()
			elif node is MultiMeshInstance3D and node.visible and (node.has_meta("authored_tree_batch") or node.has_meta("tree_crowns_batch") or node.has_meta("tree_lobes_batch") or node.has_meta("tree_trunks_batch")):
				var mm: MultiMesh = node.multimesh
				var source: Array = node.get_meta("camera_tree_transforms",[])
				if source.size()!=mm.instance_count and DisplayServer.get_name()=="headless": continue
				var bounds: AABB = mm.mesh.get_aabb()
				# Cache the conservative instance envelopes in batch-local space.
				# Rebuild when the LOD mesh changes, never query the GPU for authored trees.
				var envelopes: Array = node.get_meta("camera_tree_envelopes",[])
				if source.size()==mm.instance_count and (not node.has_meta("camera_envelope_mesh") or node.get_meta("camera_envelope_mesh")!=mm.mesh or envelopes.size()!=source.size()):
					envelopes = []
					var merged := AABB()
					for original in source:
						var envelope: AABB = original*bounds.grow(0.12)
						merged = envelope if envelopes.is_empty() else merged.merge(envelope)
						envelopes.append(envelope)
					node.set_meta("camera_tree_envelopes",envelopes)
					node.set_meta("camera_envelope_mesh",mm.mesh)
					node.set_meta("camera_batch_bounds",merged)
				var inv: Transform3D = node.global_transform.affine_inverse()
				var a: Vector3 = inv*start
				var b: Vector3 = inv*target
				if envelopes.size()==mm.instance_count and not envelopes.is_empty():
					var merged: AABB = node.get_meta("camera_batch_bounds")
					if merged.intersects_segment(a,b)==null: continue
				for index in range(mm.instance_count):
					if envelopes.size()==mm.instance_count and envelopes[index].intersects_segment(a,b)==null: continue
					var original: Transform3D
					if source.size()==mm.instance_count: original = source[index]
					else:
						original = mm.get_instance_transform(index)
						readbacks += 1
					instance_tests += 1
					if not blocks(bounds,original,a,b): continue
					if not instances.has(node): instances[node] = {}
					instances[node][index] = original
					mm.set_instance_transform(index,Transform3D(original.basis.scaled(Vector3.ONE*0.0001),original.origin))
					writes += 1
