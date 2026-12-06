extends SceneTree
const Candidate=preload("res://scripts/open_world/terrain/house_two_storey_preview.gd")
const Cutaway=preload("res://scripts/open_world/survival/continuous_cutaway.gd")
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
	var shell:Node3D
	var home:Node3D
	for chunk in scene.presenter.presented.values():
		for node in chunk.get_children():
			if node.has_node("CasaDosPlantas"):
				home=node
				shell=node.get_node("CasaDosPlantas")
	if not is_instance_valid(shell):
		push_error("FAIL: missing two storey shell")
		quit(1)
		return
	var checks:int=0
	var errors:int=0
	var sources:int=0
	var batches:int=0
	for facade in shell.get_children():
		if not facade.has_meta("c06_floor"):continue
		for batch in facade.get_children():
			if not batch.get_meta("c7_facade_batch",false):continue
			batches+=1
			var names:Array=batch.get_meta("c7_source_names")
			var transforms:Array=batch.get_meta("c7_source_transforms")
			checks+=1
			if not batch.visible or batch.multimesh.instance_count!=names.size() or transforms.size()!=names.size():errors+=1
			for i in range(names.size()):
				var part:MeshInstance3D=facade.get_node_or_null(NodePath(names[i]))
				checks+=1
				if part==null:
					errors+=1
					continue
				sources+=1
				var mismatches:Array[String]=[]
				if part.visible:mismatches.append("source_visible")
				if part.has_meta("c06_door_leaf"):mismatches.append("door")
				if part.material_override!=batch.material_override:mismatches.append("material")
				if part.cast_shadow!=batch.cast_shadow:mismatches.append("shadow")
				if part.layers!=batch.layers:mismatches.append("layers")
				if not part.transform.is_equal_approx(transforms[i]):mismatches.append("cpu_transform")
				if not part.transform.is_equal_approx(batch.multimesh.get_instance_transform(i)):mismatches.append("gpu_transform")
				if not part.mesh.size.is_equal_approx(batch.multimesh.mesh.size):mismatches.append("mesh_size")
				if not mismatches.is_empty():
					errors+=1
					print("C7_FACADE_MISMATCH ",facade.name,"/",part.name," ",mismatches)
	var candidate:Dictionary=await sample("production_batched")
	Candidate.set_facade_batching(shell,false)
	var baseline:Dictionary=await sample("production_unbatched")
	Candidate.set_facade_batching(shell,true)
	var restored:Dictionary=await sample("production_restored")
	# Exercise the real cutaway implementation with the production batches.
	var room:=Node3D.new()
	root.add_child(room)
	room.global_transform=home.global_transform
	var door_leaves:Array=[]
	for node in shell.find_children("*","MeshInstance3D",true,false):
		if node.has_meta("c06_door_leaf"):door_leaves.append(node)
	var context:Dictionary=Cutaway.build_two_storey(home,room,Vector3(1,0,1))
	var clones:Node3D=context.node
	var copied_batches:int=0
	for group in clones.get_children():
		var original:Node3D=shell.get_node_or_null(NodePath(String(group.name)))
		checks+=1
		if original==null:
			errors+=1
			continue
		for part in group.get_children():
			if part.get_meta("c7_facade_batch",false):copied_batches+=1
			if not part.get_meta("c7_facade_source",false) and not part.get_meta("c7_facade_batch",false):continue
			var source:Node3D=original.get_node_or_null(NodePath(String(part.name)))
			checks+=1
			if source==null or source.visible!=part.visible:
				errors+=1
				print("C7_CLONE_MISMATCH ",group.name,"/",part.name)
	for floor_id in [0,1]:
		Cutaway.select_floor(context,floor_id)
		for group in clones.get_children():
			checks+=1
			if group.visible!=(int(group.get_meta("c06_floor"))==floor_id):errors+=1
	for leaf in door_leaves:
		checks+=1
		if leaf.visible:errors+=1
	Cutaway.restore(context.originals)
	for leaf in door_leaves:
		checks+=1
		if not leaf.visible:errors+=1
	room.free()
	print("C7_FACADE_PRODUCTION ",JSON.stringify({"checks":checks,"failures":errors,"sources":sources,"batches":batches,"copied_batches":copied_batches,"before":baseline.draw_calls_mean,"after":candidate.draw_calls_mean,"restored":restored.draw_calls_mean,"target_met":candidate.draw_calls_mean<1200}))
	if errors>0 or sources<100 or copied_batches==0 or door_leaves.is_empty() or candidate.draw_calls_mean>=baseline.draw_calls_mean or absf(candidate.draw_calls_mean-restored.draw_calls_mean)>2.0:
		push_error("FAIL: production facade contract")
		quit(1)
		return
	print("C7_FACADE_DONE")
	quit(0)
