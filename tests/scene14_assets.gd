extends SceneTree
const Assets = preload("res://scripts/open_world/terrain/scene14_assets.gd")
const Scenery = preload("res://scripts/open_world/terrain/scenery_assets.gd")
const World = preload("res://scripts/open_world/chunk_world.gd")
const Presenter = preload("res://scripts/open_world/terrain/chunk_presenter.gd")
var checks: int = 0
var failures: int = 0
func _initialize() -> void: call_deferred("run")
func check(ok: bool,label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+label)
func count_triangles(mesh: ArrayMesh) -> int:
	var n: int = 0
	for i in range(mesh.get_surface_count()):
		var k: int = mesh.surface_get_array_index_len(i)
		n += (k if k>0 else mesh.surface_get_array_len(i))/3
	return n
func run() -> void:
	for key in Assets.KEYS:
		var mesh: ArrayMesh = Assets.mesh_for(key)
		check(mesh!=null,"imported "+key)
		if mesh==null: continue
		check(mesh==Assets.mesh_for(key),"shared resource")
		check(absf(mesh.get_aabb().position.y)<0.001,"grounded source")
		check(count_triangles(mesh)<=24000 and count_triangles(mesh)>500,"bounded imported mesh")
		var mat := mesh.surface_get_material(0) as StandardMaterial3D
		check(mat!=null and mat.albedo_texture!=null and mat.normal_enabled and mat.roughness_texture!=null,"PBR maps retained")
		print("SCENE14_MODEL ",key," tris=",count_triangles(mesh)," bounds=",mesh.get_aabb())
	var tree := Scenery.mesh_for("tree")
	check(tree!=null and tree.get_surface_count()==3 and count_triangles(tree)<=3500,"new canopy layers with bounded geometry")
	check(tree.get_aabb().size.x>0.70 and tree.get_aabb().size.z>0.75,"wide natural crown")
	var p := Presenter.new()
	root.add_child(p)
	p.setup(World.new(194,2,64,World.Profile.TOWN_ID))
	p.sync_at(Vector2(16,16),25)
	var ferns: int = 0
	var barriers: int = 0
	var tyres: int = 0
	for chunk in p.presented.values():
		for node in chunk.get_children():
			if node.has_meta("ground_cover"):
				var batch := node.get_node_or_null("Ferns") as MultiMeshInstance3D
				if batch!=null and batch.has_meta("scene14_asset"):
					ferns += batch.multimesh.instance_count
					check(batch.multimesh.instance_count<=25,"bounded fern batch")
			if not node.has_meta("roadside_prop"): continue
			for item in node.get_children():
				if item.get_meta("scene14_asset","")=="old_tyre": tyres += 1
				if item.get_meta("scene14_asset","")=="concrete_road_barrier_02":
					barriers += 1
					node.set_detail(2)
					check(not item.visible and node.replacement_parts[0].visible,"barrier near-only with far fallback")
					node.set_detail(0)
					check(item.visible and not node.replacement_parts[0].visible,"photographic near model")
	check(ferns>0 and barriers>0 and tyres>0,"three new models in real world")
	print("SCENE14 ",JSON.stringify({"checks":checks,"failures":failures,"ferns":ferns,"barriers":barriers,"tyres":tyres}))
	p.queue_free()
	await process_frame
	quit(0 if failures==0 else 1)
