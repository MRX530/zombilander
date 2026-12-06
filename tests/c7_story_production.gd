extends SceneTree
const Story=preload("res://scripts/open_world/terrain/evacuation_stories.gd")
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
	var stories:Array[Node3D]=[]
	var count:int=0
	var batches:int=0
	var checks:int=0
	var errors:int=0
	var collisions:Dictionary={}
	for chunk in scene.presenter.presented.values():
		for node in chunk.get_children():
			if node.has_meta("story_solid"):
				var shape:CollisionShape3D=node.get_child(0)
				collisions[node]=[node.transform,shape.shape,shape.transform,shape.disabled]
			if not node.has_meta("story_kind"):continue
			stories.append(node)
			for batch in node.get_meta("c7_story_batches",[]):
				batches+=1
				var parts:Array=batch.get_meta("c7_story_parts")
				var transforms:Array=batch.get_meta("c7_story_transforms")
				checks+=1
				if not batch.visible or batch.multimesh.instance_count!=parts.size():errors+=1
				for i in range(parts.size()):
					var part:MeshInstance3D=parts[i]
					count+=1
					checks+=1
					if part.visible or part.mesh!=batch.multimesh.mesh or part.material_override!=batch.material_override or part.cast_shadow!=batch.cast_shadow or part.layers!=batch.layers or not part.transform.is_equal_approx(transforms[i]) or not part.transform.is_equal_approx(batch.multimesh.get_instance_transform(i)):
						errors+=1
						print("C7_STORY_MISMATCH ",part.get_path())
	var after:Dictionary=await sample("story_production")
	for node in stories:Story.set_batching(node,false)
	var before:Dictionary=await sample("story_unbatched")
	for node in stories:Story.set_batching(node,true)
	var restored:Dictionary=await sample("story_restored")
	for body in collisions:
		var shape:CollisionShape3D=body.get_child(0)
		checks+=1
		if collisions[body]!=[body.transform,shape.shape,shape.transform,shape.disabled]:errors+=1
	# Hiding a story root must hide its batched geometry as well.
	for node in stories:
		var original:bool=node.visible
		node.hide()
		for batch in node.get_meta("c7_story_batches",[]):
			checks+=1
			if batch.is_visible_in_tree():errors+=1
		node.visible=original
	print("C7_STORY_RESULT ",JSON.stringify({"checks":checks,"failures":errors,"stories":stories.size(),"sources":count,"batches":batches,"before":before.draw_calls_mean,"after":after.draw_calls_mean,"restored":restored.draw_calls_mean,"target_met":after.draw_calls_mean<1200,"adapter":RenderingServer.get_video_adapter_name()}))
	if errors>0 or count<2 or after.draw_calls_mean>=before.draw_calls_mean or absf(after.draw_calls_mean-restored.draw_calls_mean)>2.0:
		push_error("FAIL: story batching contract")
		quit(1)
		return
	print("C7_STORY_DONE")
	quit(0)
