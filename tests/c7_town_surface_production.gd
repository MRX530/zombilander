extends SceneTree
const Batch=preload("res://scripts/open_world/terrain/town_surface_batch.gd")
func _initialize()->void:
	call_deferred("run")

func category(node:Node3D)->String:
	if node.has_meta("building_id"):
		return "buildings_scale" if node.has_method("set_world_detail") else "buildings_other"
	for key in ["ground_cover","yard_dressing","roadside_prop","authored_tree_batch","tree_trunks_batch","tree_crowns_batch","tree_lobes_batch"]:
		if node.has_meta(key):
			return "vegetation" if "tree" in key else key
	if node is MultiMeshInstance3D:
		return "other_batches"
	return "other"

func count_meshes(node:Node,counts:Dictionary)->void:
	if node is GeometryInstance3D and node.is_visible_in_tree():
		if node is MeshInstance3D and node.mesh!=null:
			counts.meshes+=1
			counts.surfaces+=node.mesh.get_surface_count()
		elif node is MultiMeshInstance3D and node.multimesh!=null and node.multimesh.mesh!=null:
			counts.batches+=1
			counts.surfaces+=node.multimesh.mesh.get_surface_count()
		if node.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			counts.shadow_casters+=1
	for child in node.get_children():
		count_meshes(child,counts)

func sample(label:String)->Dictionary:
	for i in range(3):
		await process_frame
	var times:Array[float]=[]
	var draws:float=0.0
	var mem:float=0.0
	var nodes:float=0.0
	var last:int=Time.get_ticks_usec()
	for i in range(12):
		await process_frame
		var now:int=Time.get_ticks_usec()
		times.append(float(now-last)/1000.0)
		last=now
		draws+=Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		mem=maxf(mem,Performance.get_monitor(Performance.MEMORY_STATIC))
		nodes=maxf(nodes,Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	times.sort()
	var result:Dictionary={"case":label,"median_ms":(times[5]+times[6])*0.5,"draw_calls_mean":draws/12.0,"frames":times.size(),"p95_ms":times[11],"memory_mib":mem/1048576.0,"nodes":nodes,"fps":12000.0/times.reduce(func(a,b):return a+b,0.0)}
	print("C7_RENDER_CASE ",JSON.stringify(result))
	return result

func run()->void:
	root.size=Vector2i(1920,1080)
	var scene:Node3D=load("res://scenes/open_world_exploration.tscn").instantiate()
	scene.world_seed=194
	root.add_child(scene)
	var start:int=Time.get_ticks_msec()
	while scene.preparing and Time.get_ticks_msec()-start<120000:
		await process_frame
	if scene.preparing:
		push_error("FAIL: warmup")
		quit(1)
		return
	scene.select_quality(2)
	for i in range(12):
		await process_frame
	# Freeze gameplay only during controlled A/B tests; preserve camera and geometry.
	scene.set_process(false)
	scene.set_physics_process(false)
	var chunks:Array=scene.presenter.presented.values()
	var errors:int=0
	var checks:int=0
	var count:int=0
	var batches:int=0
	var vertices:int=0
	var peak_usec:int=0
	var inventory:Dictionary={}
	for chunk in chunks:
		peak_usec=maxi(peak_usec,int(chunk.get_meta("c7_town_batch_usec",0)))
		for batch in chunk.get_meta("c7_town_surface_batches",[]):
			batches+=1
			var expected_vertices:=PackedVector3Array()
			var expected_uv:=PackedVector2Array()
			for source in batch.get_meta("c7_town_sources",[]):
				count+=1
				checks+=1
				expected_vertices.append_array(source.get_meta("c7_town_vertices"))
				expected_uv.append_array(source.get_meta("c7_town_uv"))
				if source.visible or source.mesh.surface_get_material(0)!=batch.mesh.surface_get_material(0) or source.cast_shadow!=batch.cast_shadow or source.transform!=batch.transform:errors+=1
			var arrays:Array=batch.mesh.surface_get_arrays(0)
			var actual:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
			var uv:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV]
			var normals:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
			vertices+=actual.size()
			checks+=1
			if actual!=expected_vertices or uv.size()!=expected_uv.size() or normals.size()!=actual.size():errors+=1
			else:
				for i in range(actual.size()):
					checks+=1
					if not uv[i].is_equal_approx(expected_uv[i]) or not normals[i].is_equal_approx(Vector3.UP):errors+=1
		# Attribute remaining root-level geometry without hiding buildings.
		for child in chunk.get_children():
			if not child is Node3D or not child.visible:continue
			var label:String=String(child.name)
			if child.has_meta("building_id"):label="building"
			elif child.has_meta("roadside_prop"):label="roadside"
			elif child.has_meta("art_tree"):label="tree"
			elif child.has_meta("ground_cover"):label="ground_cover"
			elif child.has_meta("yard_dressing"):label="yard_dressing"
			elif label.begins_with("@"):label=child.get_class()+" anonymous"
			else:label=label.rstrip("0123456789")
			var counts:Dictionary={"roots":0,"meshes":0,"batches":0,"surfaces":0,"shadow_casters":0}
			if inventory.has(label):counts=inventory[label]
			counts.roots+=1
			count_meshes(child,counts)
			inventory[label]=counts
	print("C7_TOWN_INVENTORY ",JSON.stringify(inventory))
	var after:Dictionary=await sample("town_production")
	for chunk in chunks:Batch.set_enabled(chunk,false)
	var before:Dictionary=await sample("town_unbatched")
	for chunk in chunks:Batch.set_enabled(chunk,true)
	var restored:Dictionary=await sample("town_restored")
	print("C7_TOWN_RESULT ",JSON.stringify({"checks":checks,"failures":errors,"sources":count,"batches":batches,"vertices":vertices,"peak_batch_usec":peak_usec,"before":before.draw_calls_mean,"after":after.draw_calls_mean,"restored":restored.draw_calls_mean,"target_met":after.draw_calls_mean<1200,"adapter":RenderingServer.get_video_adapter_name()}))
	if errors>0 or count<2 or after.draw_calls_mean>=before.draw_calls_mean or absf(after.draw_calls_mean-restored.draw_calls_mean)>2.0:
		push_error("FAIL: static town surface contract")
		quit(1)
		return
	print("C7_TOWN_DONE")
	quit(0)
