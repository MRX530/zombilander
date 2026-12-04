extends RefCounted
## Camera-only cutaway. Never disables collision or simulation. GL compatible.
const Cluster = preload("res://scripts/open_world/terrain/building_cluster.gd")
var hidden: Dictionary = {}
var split: Dictionary = {}
var instances: Dictionary = {}
var clock: float = 1.0

static func follow(camera: Camera3D, actor: Vector3, offset: Vector3, delta: float) -> void:
	var desired := actor+offset
	camera.position = desired if camera.position.distance_to(desired)>5.0 else camera.position.lerp(desired,1.0-exp(-delta*14.0))
	# Keep the orthographic direction fixed, including while following.
	camera.look_at(camera.position-offset+Vector3.UP*0.5)

static func blocks(bounds: AABB, transform: Transform3D, start: Vector3, end: Vector3) -> bool:
	var inverse := transform.affine_inverse()
	return bounds.grow(0.12).intersects_segment(inverse*start,inverse*end)!=null

func clear() -> void:
	for node in hidden:
		if is_instance_valid(node): node.visible = hidden[node]
	hidden.clear()
	for node in instances:
		if not is_instance_valid(node): continue
		for index in instances[node]: node.multimesh.set_instance_transform(index,instances[node][index])
	instances.clear()
	for chunk in split:
		if is_instance_valid(chunk):
			chunk.remove_meta("camera_cluster_split")
			Cluster.set_far(chunk,true)
	split.clear()

func step(camera: Camera3D, actor: Vector3, chunks: Dictionary, delta: float) -> void:
	clock += delta
	if clock<0.10: return
	clock = 0.0
	clear()
	var target := actor+Vector3.UP*0.85
	var start := target+camera.global_basis.z*25.0
	for chunk in chunks.values():
		if chunk.global_position.distance_to(actor)>65.0: continue
		for node in chunk.get_children():
			if node.has_meta("building_id"):
				if node.global_position.distance_to(actor)>32.0: continue
				# Compute the envelope from physical dimensions, independent of batching.
				var hit := false
				for shape in node.find_children("*","CollisionShape3D",true,false):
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
			elif node is MeshInstance3D and node.has_meta("art_tree") and node.visible:
				if blocks(node.get_aabb(),node.global_transform,start,target):
					hidden[node] = true
					node.hide()
			elif node is MultiMeshInstance3D and node.visible and (node.has_meta("authored_tree_batch") or node.has_meta("tree_crowns_batch") or node.has_meta("tree_lobes_batch") or node.has_meta("tree_trunks_batch")):
				if DisplayServer.get_name()=="headless": continue
				var mm: MultiMesh = node.multimesh
				var bounds: AABB = mm.mesh.get_aabb()
				for index in range(mm.instance_count):
					var original: Transform3D = mm.get_instance_transform(index)
					if not blocks(bounds,node.global_transform*original,start,target): continue
					if not instances.has(node): instances[node] = {}
					instances[node][index] = original
					mm.set_instance_transform(index,Transform3D(original.basis.scaled(Vector3.ONE*0.0001),original.origin))
