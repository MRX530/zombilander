extends SceneTree
const World = preload("res://scripts/open_world/chunk_world.gd")
const Presenter = preload("res://scripts/open_world/terrain/chunk_presenter.gd")
const Scenery = preload("res://scripts/open_world/terrain/scenery_assets.gd")
var checks: int = 0
var failures: int = 0
func _initialize() -> void: call_deferred("run")
func check(ok: bool,label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+label)
func run() -> void:
	var presenter := Presenter.new()
	root.add_child(presenter)
	presenter.setup(World.new(194,2,64,World.Profile.TOWN_ID))
	var chunk := Node3D.new()
	presenter.add_child(chunk)
	presenter.presented[Vector2i.ZERO] = chunk
	var trees: Array = []
	for i in range(3):
		trees.append({"id":"scene08_tree_"+str(i),"position":Vector2(4.0+i*6.0,10.0),"ground":0.0,"height":5.0,"variant":i})
	presenter.build_tree_batches(chunk,Vector2i.ZERO,trees)
	var broadleaf: MultiMeshInstance3D
	var palm: MultiMeshInstance3D
	var authored_count: int = 0
	for child in chunk.get_children():
		if child.has_meta("authored_tree_batch"):
			authored_count += child.multimesh.instance_count
			if child.multimesh.mesh==Scenery.mesh_for("tree"): broadleaf = child
		if child.has_meta("tree_crowns_batch") and child.get_meta("near_mesh")==presenter.palm_mesh: palm = child
	check(authored_count==2 and is_instance_valid(broadleaf),"two authored species, including textured broadleaf")
	check(is_instance_valid(palm),"palm batch exists")
	if broadleaf!=null:
		var triangles: int = 0
		var mesh: ArrayMesh = broadleaf.multimesh.mesh
		for i in range(mesh.get_surface_count()):
			triangles += mesh.surface_get_array_index_len(i)/3
		check(triangles>1000 and triangles<=3500,"bounded authored tree triangles")
	for quality in [0,1,2]:
		presenter.set_quality(quality)
		for tier in [0,1,2,0]:
			presenter.apply_lod(Vector2i.ZERO,tier)
			if palm!=null: check(palm.visible and palm.multimesh.mesh==presenter.palm_mesh,"palm shape stable q=%d lod=%d"%[quality,tier])
			if broadleaf!=null: check(broadleaf.visible==(quality>0 and tier==0 or quality==2 and tier==1),"authored visibility q=%d lod=%d"%[quality,tier])
			for child in chunk.get_children():
				if child.has_meta("tree_lobes_batch"):
					check(child.get_meta("replaced",false),"non-palm fallback lobes hidden with authored mesh")
	print("SCENE08_TREE_LOD ",JSON.stringify({"checks":checks,"failures":failures}))
	presenter.free()
	quit(0 if failures==0 else 1)
