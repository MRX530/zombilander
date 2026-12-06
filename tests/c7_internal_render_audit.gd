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
	var homes:Array[Node3D]=[]
	var subgroups:Dictionary={}
	for chunk in scene.presenter.presented.values():
		for home in chunk.get_children():
			if not home is Node3D or not home.is_visible_in_tree() or not home.has_method("set_static_batching"):continue
			homes.append(home)
			for child in home.get_children():
				if not child is Node3D or not child.is_visible_in_tree():continue
				var key:String=String(child.name)
				if child is MeshInstance3D:key="direct_mesh"
				elif child is MultiMeshInstance3D:key="direct_batch"
				elif key.begins_with("@"):key="other_container"
				if not subgroups.has(key):subgroups[key]=[]
				subgroups[key].append(child)
	var inventory:Dictionary={}
	for key in subgroups:
		var counts:Dictionary={"meshes":0,"batches":0,"surfaces":0,"shadow_casters":0}
		for child in subgroups[key]:count_meshes(child,counts)
		inventory[key]=counts
	print("C7_INTERNAL_INVENTORY ",JSON.stringify(inventory))
	var baseline:Dictionary=await sample("internal_before")
	# Isolate the remaining expensive subtrees; restore immediately.
	for key in subgroups:
		if int(inventory[key].surfaces)<15:continue
		for child in subgroups[key]:child.hide()
		await sample("without_"+key)
		for child in subgroups[key]:child.show()
	var originals:Array[MeshInstance3D]=[]
	var trials:Array[MeshInstance3D]=[]
	var triangles:int=0
	for home in homes:
		# Never modify authored cutaway/interactive shells. Only test ordinary
		# static exterior relief under its existing visibility parent.
		if home.get_meta("continuous_pilot",false) or home.get_meta("authored_house_model",false) or home.get_meta("two_storey_preview",false):continue
		for parent in [home,home.get_node_or_null("ReferenceArchitecture"),home.get_node_or_null("TropicalDetails")]:
			if not is_instance_valid(parent) or not parent.is_visible_in_tree():continue
			var groups:Dictionary={}
			for node in parent.get_children():
				if not node is MeshInstance3D or not node.is_visible_in_tree() or node.mesh==null:continue
				if node.get_script()!=null or node.get_child_count()!=0 or node.skin!=null or node.material_overlay!=null or node.transparency!=0.0:continue
				if node.mesh.get_surface_count()!=1 or node.mesh.surface_get_primitive_type(0)!=Mesh.PRIMITIVE_TRIANGLES:continue
				if node.transform.basis.determinant()<=0.0:continue
				if node.has_meta("roof_style") or node.has_meta("public_roof") or node.has_meta("flat_slab") or node.has_meta("wall_support") or node.has_meta("scene09_wall_panel"):continue
				var label:String=String(node.name).to_lower()
				var protected:bool=false
				for token in ["roof","wall","door","window","floor","ceiling","slab","canopy","lamp","shutter","gate","stair"]:
					if token in label:protected=true;break
				if protected:continue
				var extent:Vector3=(node.transform*node.get_aabb()).size
				# Small fixed relief only; no structural walls or roof slabs.
				if maxf(extent.x,maxf(extent.y,extent.z))>1.4:continue
				var mat:=node.get_active_material(0) as StandardMaterial3D
				if mat==null or mat.uv1_triplanar or mat.uv2_triplanar or mat.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED:continue
				var key:Array=[mat,node.cast_shadow,node.layers]
				if not groups.has(key):groups[key]=[]
				groups[key].append(node)
			for key in groups:
				var parts:Array=groups[key]
				if parts.size()<2:continue
				# SurfaceTool bakes transforms into a single mesh per identical
				# material/shadow/layer, including differing primitive meshes.
				var st:=SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				st.set_material(key[0])
				for part in parts:
					st.append_from(part.mesh,0,part.transform)
				var mesh:=st.commit()
				if mesh==null or mesh.get_surface_count()!=1:continue
				var trial:=MeshInstance3D.new()
				trial.mesh=mesh
				trial.material_override=key[0]
				trial.cast_shadow=key[1]
				trial.layers=key[2]
				parent.add_child(trial)
				trials.append(trial)
				var arrays:Array=mesh.surface_get_arrays(0)
				var indices=arrays[Mesh.ARRAY_INDEX]
				triangles+=int((indices.size() if indices!=null and not indices.is_empty() else arrays[Mesh.ARRAY_VERTEX].size())/3.0)
				for part in parts:
					originals.append(part)
					part.hide()
	print("C7_INTERNAL_MERGE ",JSON.stringify({"source_meshes":originals.size(),"merged_meshes":trials.size(),"triangles":triangles,"buildings":homes.size()}))
	var candidate:Dictionary=await sample("internal_merge")
	for trial in trials:trial.free()
	for part in originals:part.show()
	var restored:Dictionary=await sample("internal_restored")
	print("C7_INTERNAL_RESULT ",JSON.stringify({"before":baseline.draw_calls_mean,"candidate":candidate.draw_calls_mean,"restored":restored.draw_calls_mean,"target_met":candidate.draw_calls_mean<1200,"reduction":baseline.draw_calls_mean-candidate.draw_calls_mean}))
	if absf(restored.draw_calls_mean-baseline.draw_calls_mean)>2.0:
		push_error("FAIL: restored draw calls differ")
		quit(1)
		return
	print("C7_INTERNAL_DONE")
	quit(0)
