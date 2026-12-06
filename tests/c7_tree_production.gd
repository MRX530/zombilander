extends SceneTree
const Batch=preload("res://scripts/open_world/terrain/town_tree_batch.gd")
const Visibility=preload("res://scripts/open_world/environment/camera_visibility.gd")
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
	# Clear any active player-camera blockers before the controlled A/B test.
	scene.camera_visibility.clear()
	var errors:int=0
	var checks:int=0
	var sources:int=0
	var batches:int=0
	for chunk in chunks:
		for batch in chunk.get_meta("c7_town_tree_batches",[]):
			batches+=1
			var parts:Array=batch.get_meta("c7_tree_sources")
			var transforms:Array=batch.get_meta("camera_tree_transforms")
			checks+=1
			if not batch.visible or batch.multimesh.instance_count!=parts.size():errors+=1
			for i in range(parts.size()):
				var part:MeshInstance3D=parts[i]
				sources+=1
				checks+=1
				if part.visible or part.mesh!=batch.multimesh.mesh or part.material_override!=batch.material_override or part.cast_shadow!=batch.cast_shadow or part.layers!=batch.layers or not part.transform.is_equal_approx(transforms[i]) or not part.transform.is_equal_approx(batch.multimesh.get_instance_transform(i)):errors+=1
			# Compare compacted instance set with original per-tree intersection.
			for part in parts:
				var center:Vector3=part.global_transform*part.get_aabb().get_center()
				var a:Vector3=center+Vector3.UP*15.0
				var b:Vector3=center-Vector3.UP*15.0
				var kept:Array[Transform3D]=[]
				for i in range(parts.size()):
					if not Visibility.blocks(parts[i].get_aabb(),parts[i].global_transform,a,b):kept.append(transforms[i])
				var removed:int=Batch.cutaway(batch,a,b)
				checks+=1
				if removed!=parts.size()-kept.size() or (removed>0 and batch.multimesh.visible_instance_count!=kept.size()):errors+=1
				for i in range(kept.size()):
					checks+=1
					if not batch.multimesh.get_instance_transform(i).is_equal_approx(kept[i]):errors+=1
				Batch.restore_instances(batch)
				checks+=1
				if batch.multimesh.visible_instance_count!=-1:errors+=1
	var after:Dictionary=await sample("trees_production")
	for chunk in chunks:Batch.set_enabled(chunk,false)
	var before:Dictionary=await sample("trees_unbatched")
	for chunk in chunks:Batch.set_enabled(chunk,true)
	var restored:Dictionary=await sample("trees_restored")
	print("C7_TREE_RESULT ",JSON.stringify({"checks":checks,"failures":errors,"sources":sources,"batches":batches,"before":before.draw_calls_mean,"after":after.draw_calls_mean,"restored":restored.draw_calls_mean,"target_met":after.draw_calls_mean<1200,"adapter":RenderingServer.get_video_adapter_name()}))
	if errors>0 or sources<2 or after.draw_calls_mean>=before.draw_calls_mean or absf(after.draw_calls_mean-restored.draw_calls_mean)>2.0:
		push_error("FAIL: tree batching contract")
		quit(1)
		return
	print("C7_TREE_DONE")
	quit(0)
