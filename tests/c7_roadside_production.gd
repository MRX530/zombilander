extends SceneTree
const Batch=preload("res://scripts/open_world/terrain/roadside_batch.gd")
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
	print("C7_ROADSIDE_HARDWARE ",JSON.stringify({"adapter":RenderingServer.get_video_adapter_name(),"chunks":chunks.size(),"viewport":str(root.size)}))
	var errors:int=0
	var checks:int=0
	var count:int=0
	var groups:int=0
	var solids:Dictionary={}
	for chunk in chunks:
		var result:Dictionary=verify(chunk)
		errors+=result.errors
		checks+=result.checks
		count+=result.sources
		groups+=result.batches
		solids[chunk]=collision_signature(chunk)
	var after:Dictionary=await sample("roadside_production")
	for chunk in chunks:Batch.restore(chunk)
	var before:Dictionary=await sample("roadside_unbatched")
	for chunk in chunks:Batch.prepare(chunk)
	var restored:Dictionary=await sample("roadside_restored")
	# Exercise real presenter LOD transitions; compare exact visible source
	# set, materials, shadows and transforms against the unbatched policy.
	for cell in scene.presenter.presented:
		var chunk:Node3D=scene.presenter.presented[cell]
		if chunk.get_meta("c7_roadside_sources",[]).is_empty():continue
		var original_tier:int=int(chunk.get_meta("lod",0))
		for tier in [2,1,0,original_tier]:
			scene.presenter.apply_lod(cell,tier)
			var result:Dictionary=verify(chunk)
			errors+=result.errors
			checks+=result.checks
			var represented:Dictionary=visibility_signature(chunk,true)
			Batch.restore(chunk)
			var expected:Dictionary=visibility_signature(chunk,false)
			checks+=2
			if represented!=expected:
				errors+=1
				print("C7_ROADSIDE_MISMATCH visibility ",cell," ",tier)
			if collision_signature(chunk)!=solids[chunk]:
				errors+=1
				print("C7_ROADSIDE_MISMATCH collision ",cell," ",tier)
			Batch.prepare(chunk)
	print("C7_ROADSIDE_RESULT ",JSON.stringify({"checks":checks,"failures":errors,"sources":count,"batches":groups,"before":before.draw_calls_mean,"after":after.draw_calls_mean,"restored":restored.draw_calls_mean,"target_met":after.draw_calls_mean<1200}))
	if errors>0 or count<2 or after.draw_calls_mean>=before.draw_calls_mean or absf(after.draw_calls_mean-restored.draw_calls_mean)>2.0:
		push_error("FAIL: roadside production contract")
		quit(1)
		return
	print("C7_ROADSIDE_DONE")
	quit(0)

func verify(chunk:Node3D)->Dictionary:
	var errors:int=0
	var checks:int=0
	var sources:int=0
	var batches:int=0
	for batch in chunk.get_meta("c7_roadside_batches",[]):
		batches+=1
		var parts:Array=batch.get_meta("c7_roadside_parts")
		var transforms:Array=batch.get_meta("c7_roadside_transforms")
		checks+=1
		if not batch.visible or batch.multimesh.instance_count!=parts.size():errors+=1
		for i in range(parts.size()):
			var part:MeshInstance3D=parts[i]
			sources+=1
			checks+=1
			var local:Transform3D=chunk.global_transform.affine_inverse()*part.global_transform
			if part.visible or part.mesh!=batch.multimesh.mesh or part.get_active_material(0)!=batch.material_override or part.cast_shadow!=batch.cast_shadow or part.layers!=batch.layers or not local.is_equal_approx(transforms[i]) or not local.is_equal_approx(batch.multimesh.get_instance_transform(i)):
				errors+=1
				print("C7_ROADSIDE_MISMATCH part ",part.get_path())
	return {"errors":errors,"checks":checks,"sources":sources,"batches":batches}

func visibility_signature(chunk:Node3D,batched:bool)->Dictionary:
	var result:Dictionary={}
	var hidden:Array=chunk.get_meta("c7_roadside_sources",[]) if batched else []
	for prop in chunk.get_children():
		if not prop.has_meta("roadside_prop"):continue
		for part in prop.find_children("*","MeshInstance3D",true,false):
			var shown:bool=part in hidden or Batch.locally_visible(part,chunk)
			if shown:result[String(part.get_path())]=[part.mesh,part.get_active_material(0),part.cast_shadow,part.layers,part.global_transform]
	return result

func collision_signature(chunk:Node3D)->Dictionary:
	var result:Dictionary={}
	for prop in chunk.get_children():
		if not prop.has_meta("roadside_prop"):continue
		for shape in prop.find_children("*","CollisionShape3D",true,false):
			result[String(shape.get_path())]=[shape.shape,shape.disabled,shape.global_transform]
	return result
