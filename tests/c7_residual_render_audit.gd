extends SceneTree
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
	var last:int=Time.get_ticks_usec()
	for i in range(12):
		await process_frame
		var now:int=Time.get_ticks_usec()
		times.append(float(now-last)/1000.0)
		last=now
		draws+=Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	times.sort()
	var result:Dictionary={"case":label,"median_ms":(times[5]+times[6])*0.5,"draw_calls_mean":draws/12.0,"frames":times.size()}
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
	var groups:Dictionary={}
	var inventory:Dictionary={}
	for chunk in scene.presenter.presented.values():
		if not is_instance_valid(chunk):
			continue
		for child in chunk.get_children():
			if not child is Node3D or not child.is_visible_in_tree():
				continue
			var key:String=category(child)
			if not groups.has(key):
				groups[key]=[]
				inventory[key]={"roots":0,"meshes":0,"batches":0,"surfaces":0,"shadow_casters":0}
			groups[key].append(child)
			inventory[key].roots+=1
			count_meshes(child,inventory[key])
	print("C7_RENDER_INVENTORY ",JSON.stringify(inventory))
	print("C7_RENDER_HARDWARE ",JSON.stringify({"adapter":RenderingServer.get_video_adapter_name(),"viewport":str(root.size),"chunks":scene.presenter.presented.size()}))
	await sample("baseline_frozen")
	var measured:int=0
	for key in ["buildings_scale","buildings_other","vegetation","ground_cover","yard_dressing","roadside_prop","other_batches"]:
		if not groups.has(key):
			continue
		for node in groups[key]:
			node.hide()
		await sample("without_"+key)
		for node in groups[key]:
			node.show()
		measured+=1
	await sample("baseline_restored")
	# Experiment only: combine already-approved static batches across buildings
	# within each chunk, preserving transforms, material, layers and shadows.
	# Production visibility / LOD code is untouched.
	var merged:Array[MultiMeshInstance3D]=[]
	var originals:Array[MultiMeshInstance3D]=[]
	var instance_count:int=0
	for chunk in scene.presenter.presented.values():
		var compatible:Dictionary={}
		for home in chunk.get_children():
			if not home is Node3D or not home.is_visible_in_tree() or not home.has_method("set_static_batching"):continue
			if home.get_meta("continuous_pilot",false) or home.get_meta("authored_house_model",false) or home.get_meta("two_storey_preview",false):continue
			for batch in home.static_batches:
				if not batch.is_visible_in_tree() or batch.multimesh==null:continue
				var mm:MultiMesh=batch.multimesh
				if mm.mesh==null or mm.use_colors or mm.use_custom_data or mm.visible_instance_count!=-1:continue
				if batch.material_override==null or batch.material_overlay!=null or batch.transparency!=0.0:continue
				# Conservative: don't move shader-dependent or interactive geometry.
				if not batch.material_override is StandardMaterial3D:continue
				var key:Array=[mm.mesh,batch.material_override,batch.cast_shadow,batch.layers]
				if not compatible.has(key):compatible[key]=[]
				compatible[key].append(batch)
		for key in compatible:
			var group:Array=compatible[key]
			if group.size()<2:continue
			var transforms:Array[Transform3D]=[]
			for batch in group:
				var relative:Transform3D=chunk.global_transform.affine_inverse()*batch.global_transform
				for index in range(batch.multimesh.instance_count):
					transforms.append(relative*batch.multimesh.get_instance_transform(index))
			if transforms.is_empty():continue
			var combined:=MultiMesh.new()
			combined.transform_format=MultiMesh.TRANSFORM_3D
			combined.mesh=key[0]
			combined.instance_count=transforms.size()
			var bounds:=AABB()
			for i in range(transforms.size()):
				combined.set_instance_transform(i,transforms[i])
				var envelope:AABB=transforms[i]*combined.mesh.get_aabb()
				bounds=envelope if i==0 else bounds.merge(envelope)
			combined.custom_aabb=bounds
			var trial:=MultiMeshInstance3D.new()
			trial.multimesh=combined
			trial.material_override=key[1]
			trial.cast_shadow=key[2]
			trial.layers=key[3]
			chunk.add_child(trial)
			merged.append(trial)
			instance_count+=transforms.size()
			for batch in group:
				originals.append(batch)
				batch.hide()
	print("C7_CROSS_BATCH_INVENTORY ",JSON.stringify({"original_batches":originals.size(),"merged_batches":merged.size(),"instances":instance_count}))
	await sample("cross_batch_experiment")
	for batch in merged:batch.free()
	for batch in originals:batch.show()
	await sample("cross_batch_restored")
	if measured<2:
		push_error("FAIL: insufficient categories")
		quit(1)
		return
	print("C7_RENDER_DONE ",measured)
	quit(0)
