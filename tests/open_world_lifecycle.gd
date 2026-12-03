extends SceneTree
## Real scene lifecycle: move, enter building, switch floor, exit or close while
## a floor is detached. Check object identity, not noisy process RSS alone.
const Levels = preload("res://scripts/open_world/survival/interior_levels.gd")
const Architecture = preload("res://scripts/open_world/generation/building_architecture.gd")
var failures: int = 0
var cycles: int = 3
var output: String = ""
func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--cycles="): cycles = clampi(int(arg.trim_prefix("--cycles=")),1,5)
		elif arg.begins_with("--output="): output = arg.trim_prefix("--output=")
	call_deferred("run")
func check(ok: bool,message: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: "+message)
func key(code: int,down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.pressed = down
	Input.parse_input_event(e)
func shot(label: String) -> void:
	if output.is_empty() or DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	check(img!=null and not img.is_empty() and img.save_png(output.path_join(label+".png"))==OK,"graphical evidence "+label)
func run() -> void:
	root.size = Vector2i(640,360)
	if not output.is_empty(): DirAccess.make_dir_recursive_absolute(output)
	var baseline: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	for cycle in range(cycles):
		var scene = load("res://scenes/open_world_exploration.tscn").instantiate()
		root.add_child(scene)
		var start: int = Time.get_ticks_msec()
		while scene.preparing and Time.get_ticks_msec()-start<90000: await process_frame
		if scene.preparing:
			push_error("FAIL: warmup timeout")
			quit(1)
			return
		scene.select_quality(2)
		var before: Vector3 = scene.player.position
		key(KEY_D,true)
		for i in range(660 if DisplayServer.get_name()=="headless" else 120): await physics_frame
		key(KEY_D,false)
		# The denser town can block the original straight route. Continue with
		# real keyboard movement in alternative directions until an eviction
		# is observed; keep the same non-empty detached-cache assertion.
		if DisplayServer.get_name()=="headless":
			for code in [KEY_S,KEY_W,KEY_A]:
				if not scene.presenter.cache.entries.is_empty(): break
				key(code,true)
				for i in range(660):
					await physics_frame
					if not scene.presenter.cache.entries.is_empty(): break
				key(code,false)
		var travel: float = scene.player.position.distance_to(before)
		check(travel>1.0 and not scene.dead,"actual exterior movement")
		if DisplayServer.get_name()!="headless":
			check(scene.ambience.audio.playback_enabled and scene.ambience.audio.wind.playing,"actual ambient playback active")
		if cycle==0: await shot("exterior")
		# Reposition to a deterministic existing multi-floor entrance for the
		# lifecycle probe. Entry and stairs use their real gameplay methods.
		scene.set_physics_process(false)
		var site: String = ""
		var direction: int = 0
		for id in scene.humans.supplies.active:
			var info: Dictionary = scene.humans.supplies.active[id]
			var old: Array[int] = Levels.available(info.interior_kind,id,scene.world_seed)
			var floors: Array[int] = Architecture.levels(info.architecture,old.has(-1))
			if floors.size()>1 and scene.survival.interiors.door(id)!="barred" and not scene.global_sim.incidents.burning(id):
				site = id
				direction = 1 if floors[-1]>0 else -1
				break
		if site.is_empty():
			push_error("FAIL: no multi-floor entrance")
			quit(1)
			return
		var point: Vector2 = scene.humans.supplies.active[site].position
		var local: Vector2 = scene.presenter.origin.to_local(point)
		scene.player.position = Vector3(local.x,scene.presenter.field.height_at(point.x,point.y)+0.15,local.y)
		check(scene.enter_interior(point),"enter existing building")
		if not is_instance_valid(scene.interior):
			quit(1)
			return
		var ground_id: int = scene.interior.get_instance_id()
		var landing: Vector2 = scene.interior.stair_landing
		scene.player.position = scene.interior.to_global(Vector3(landing.x,0.15,landing.y))
		await scene.switch_floor(direction)
		check(scene.interior_floor!=0 and scene.floor_cache.size()==2,"real stair transition creates two floors")
		var floor_id: int = scene.interior.get_instance_id()
		var ground = instance_from_id(ground_id)
		check(is_instance_valid(ground) and ground.get_parent()==null,"previous floor intentionally detached")
		# Resume actual simulation upstairs, not just the floor-switch tween.
		scene.ambience.inside_event_clock = 0.0
		scene.set_physics_process(true)
		for i in range(30): await physics_frame
		scene.set_physics_process(false)
		if cycle==0: await shot("other-floor")
		# Alternate normal exit and direct scene teardown from a non-ground floor.
		if cycle==0 and cycles>1:
			var upstairs_landing: Vector2 = scene.interior.stair_landing
			scene.player.position = scene.interior.to_global(Vector3(upstairs_landing.x,0.15,upstairs_landing.y))
			await scene.switch_floor(-direction)
			check(scene.interior_floor==0,"return to ground")
			scene.leave_interior()
			await process_frame
			check(not is_instance_id_valid(ground_id) and not is_instance_id_valid(floor_id),"normal exit frees every cached floor")
		var detached_ids: Array[int] = []
		for entry in scene.presenter.cache.entries.values(): detached_ids.append(entry.get_instance_id())
		if DisplayServer.get_name()=="headless": check(not detached_ids.is_empty(),"real movement populated detached terrain cache")
		var scene_id: int = scene.get_instance_id()
		var audio_id: int = scene.ambience.audio.get_instance_id()
		scene.queue_free()
		# Allow deferred deletion and audio mixer cleanup while the tree lives.
		for i in range(12): await process_frame
		var leaked: int = 0
		for id in detached_ids:
			if is_instance_id_valid(id): leaked += 1
		check(leaked==0,"detached cached terrain released")
		check(not is_instance_id_valid(scene_id) and not is_instance_id_valid(audio_id),"scene and audio node released")
		check(not is_instance_id_valid(ground_id) and not is_instance_id_valid(floor_id),"all floor nodes released on closing scene")
		var orphans: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
		print("LIFECYCLE ",JSON.stringify({"cycle":cycle+1,"travel_m":travel,"scene_freed":not is_instance_id_valid(scene_id),"ground_freed":not is_instance_id_valid(ground_id),"other_floor_freed":not is_instance_id_valid(floor_id),"detached_terrain":detached_ids.size(),"orphan_delta":orphans-baseline,"static_memory_mb":float(Performance.get_monitor(Performance.MEMORY_STATIC))/1048576.0}))
		check(orphans<=baseline,"orphan nodes return to baseline")
	print("Lifecycle: ",failures," failures")
	quit(0 if failures==0 else 1)
