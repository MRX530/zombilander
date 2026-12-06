extends SceneTree
const Candidate=preload("res://scripts/open_world/terrain/house_two_storey_preview.gd")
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
	for chunk in scene.presenter.presented.values():
		for home in chunk.get_children():
			if home.has_node("CasaDosPlantas"):shell=home.get_node("CasaDosPlantas")
	if shell==null:
		push_error("FAIL: missing shell")
		quit(1)
		return
	print("C7_NEXT_HARDWARE ",JSON.stringify({"adapter":RenderingServer.get_video_adapter_name(),"viewport":str(root.size),"chunks":scene.presenter.presented.size()}))
	var baseline:Dictionary=await sample("production_baseline")
	Candidate.set_facade_batching(shell,false)
	var unit:=BoxMesh.new()
	var sources:Array[MeshInstance3D]=[]
	var trials:Array[MultiMeshInstance3D]=[]
	for facade in shell.get_children():
		if not facade.has_meta("c06_floor") or not facade.has_meta("c06_normal"):continue
		var groups:Dictionary={}
		for part in facade.get_children():
			if not part is MeshInstance3D or not part.visible or not part.mesh is BoxMesh:continue
			if not part.get_meta("c7_facade_source",false):continue
			if part.mesh.subdivide_width!=0 or part.mesh.subdivide_height!=0 or part.mesh.subdivide_depth!=0:continue
			var mat:=part.material_override as StandardMaterial3D
			if mat==null or not mat.uv1_triplanar or not mat.uv1_world_triplanar:continue
			var semantic:String=""
			for token in ["Jamb","Below","Lintel","Frame","Head","Sill","Recess","Grille","Crossbar","Board"]:
				if token in String(part.name):semantic=token;break
			if semantic.is_empty():continue
			var key:Array=[unit,mat,part.cast_shadow,part.layers,semantic]
			if not groups.has(key):groups[key]=[]
			groups[key].append(part)
		append_trials(facade,groups,true,sources,trials)
	print("C7_NEXT_NORMALIZED ",JSON.stringify({"sources":sources.size(),"batches":trials.size()}))
	var normalized:Dictionary=await sample("normalized_facade")
	for trial in trials:trial.free()
	Candidate.set_facade_batching(shell,true)
	var norm_restored:Dictionary=await sample("normalized_restored")
	sources.clear()
	trials.clear()
	# Frozen experiment only. Never modify production LOD or collision paths.
	for chunk in scene.presenter.presented.values():
		var groups:Dictionary={}
		for prop in chunk.get_children():
			if not prop.has_meta("roadside_prop") or not prop.is_visible_in_tree():continue
			if prop.has_meta("authored_vehicle"):continue
			for part in prop.find_children("*","MeshInstance3D",true,false):
				if not part.is_visible_in_tree() or part.mesh==null or part.mesh.get_surface_count()!=1:continue
				if part.get_script()!=null or part.get_child_count()!=0 or part.skin!=null or part.material_overlay!=null or part.transparency!=0.0:continue
				var mat:=part.get_active_material(0) as StandardMaterial3D
				if mat==null or mat.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED or mat.uv2_triplanar or (mat.uv1_triplanar and not mat.uv1_world_triplanar):continue
				var key:Array=[part.mesh,mat,part.cast_shadow,part.layers]
				if not groups.has(key):groups[key]=[]
				groups[key].append(part)
		append_trials(chunk,groups,false,sources,trials)
	print("C7_NEXT_ROADSIDE ",JSON.stringify({"sources":sources.size(),"batches":trials.size()}))
	var roadside:Dictionary=await sample("roadside_fixture_batch")
	for trial in trials:trial.free()
	for part in sources:part.show()
	var restored:Dictionary=await sample("roadside_restored")
	print("C7_NEXT_RESULT ",JSON.stringify({"baseline":baseline.draw_calls_mean,"normalized":normalized.draw_calls_mean,"normalized_restored":norm_restored.draw_calls_mean,"roadside":roadside.draw_calls_mean,"restored":restored.draw_calls_mean,"target_met":minf(normalized.draw_calls_mean,roadside.draw_calls_mean)<1200}))
	if absf(restored.draw_calls_mean-baseline.draw_calls_mean)>2.0 or absf(norm_restored.draw_calls_mean-baseline.draw_calls_mean)>2.0:
		push_error("FAIL: restoration changed scene")
		quit(1)
		return
	print("C7_NEXT_DONE")
	quit(0)

func append_trials(parent:Node3D,groups:Dictionary,normalize:bool,sources:Array[MeshInstance3D],trials:Array[MultiMeshInstance3D])->void:
	for key in groups:
		var parts:Array=groups[key]
		if parts.size()<2:continue
		var mm:=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.mesh=key[0]
		mm.instance_count=parts.size()
		var bounds:=AABB()
		for i in range(parts.size()):
			var part:MeshInstance3D=parts[i]
			var transform:Transform3D=parent.global_transform.affine_inverse()*part.global_transform
			if normalize:transform=transform*Transform3D(Basis.from_scale(part.mesh.size),Vector3.ZERO)
			mm.set_instance_transform(i,transform)
			var box:AABB=transform*mm.mesh.get_aabb()
			bounds=box if i==0 else bounds.merge(box)
		mm.custom_aabb=bounds
		var trial:=MultiMeshInstance3D.new()
		trial.multimesh=mm
		trial.material_override=key[1]
		trial.cast_shadow=key[2]
		trial.layers=key[3]
		parent.add_child(trial)
		trials.append(trial)
		for part in parts:
			sources.append(part)
			part.hide()
