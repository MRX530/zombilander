extends SceneTree
const BuildQueue = preload("res://scripts/open_world/streaming/chunk_build_queue.gd")
const NodeCache = preload("res://scripts/open_world/streaming/chunk_node_cache.gd")
const Origin = preload("res://scripts/open_world/core/floating_origin.gd")
const DetailPolicy = preload("res://scripts/open_world/terrain/detail_policy.gd")
const WorldModel = preload("res://scripts/open_world/chunk_world.gd")
const Presenter = preload("res://scripts/open_world/terrain/chunk_presenter.gd")
const Quality = preload("res://scripts/open_world/terrain/quality_profile.gd")
const Prediction = preload("res://scripts/open_world/streaming/chunk_prediction.gd")
const Capture = preload("res://scripts/open_world/diagnostics/performance_capture.gd")
var checks: int = 0
var failures: int = 0
func check(ok: bool,label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+label)
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var capture = Capture.new()
	capture.begin({"test":true},1000000)
	capture.frame(1000000)
	capture.frame(1100000)
	capture.frame(1200000)
	capture.add_timing("ai",4000)
	capture.add_timing("ai",6000)
	var report: Dictionary = capture.summary()
	check(is_equal_approx(report.frame_time.fps,10.0),"wall-clock capture measures actual FPS")
	check(is_equal_approx(report.cpu_sections.ai.avg_ms_per_call,5.0),"CPU timing mean")
	check(capture.remaining(31000000)==0,"bounded 30-second capture")
	var stamp: int = capture.stamp()
	capture.mark("ai.human.decision_supply",stamp)
	check(capture.summary().cpu_sections.has("ai.human.decision_supply"),"nested AI timing recorded")
	capture.finish()
	check(capture.stamp()==-1 and capture.mark("disabled",stamp)==-1,"disabled profiling is inert")
	check(not capture.summary().cpu_sections.has("disabled"),"disabled timing not recorded")
	var profile = Quality.new(true)
	check(profile.level==Quality.Level.BALANCED,"mobile starts balanced")
	for i in range(100): profile.sample(0.05)
	check(profile.level==Quality.Level.LOW,"sustained low FPS lowers detail")
	for i in range(750): profile.sample(1.0/60.0)
	check(profile.level==Quality.Level.BALANCED,"sustained recovery raises detail")
	profile.choose(Quality.Level.HIGH)
	for i in range(150): profile.sample(0.05)
	check(profile.level==Quality.Level.HIGH and not profile.automatic,"manual override stable")
	check(profile.render_scale(true)==1.0,"high profile uses full 3D resolution")
	profile.choose(Quality.Level.LOW)
	check(is_equal_approx(profile.render_scale(true),0.65),"low mobile reduces only 3D buffer")
	var desktop_profile = Quality.new(false)
	for i in range(180): desktop_profile.sample(1.0/40.0)
	check(desktop_profile.level==Quality.Level.BALANCED,"Windows adapts before FPS drops below thirty")
	for i in range(600): desktop_profile.sample(1.0/60.0)
	check(desktop_profile.level==Quality.Level.BALANCED,"Windows recovery hysteresis avoids oscillation")
	for i in range(500): desktop_profile.sample(1.0/60.0)
	check(desktop_profile.level==Quality.Level.HIGH,"Windows sustained recovery")
	var prepared: Dictionary = Prediction.prepare(194,Vector2i(-1,2))
	check(prepared.mesh.cell==Vector2i(-1,2) and prepared.has("cover") and prepared.has("props"),"data-only predictive chunk preparation")
	var prediction = Prediction.new()
	prediction.enabled = true
	prediction.request(194,Vector2i(-1,2))
	var deadline: int = Time.get_ticks_msec()+10000
	while prediction.worker!=null and Time.get_ticks_msec()<deadline:
		prediction.poll()
		await process_frame
	var threaded: Dictionary = prediction.take(Vector2i(-1,2))
	check(not threaded.is_empty() and threaded==prepared,"background data is deterministic and available")
	prediction.stop()
	check(prediction.worker==null and prediction.ready.is_empty(),"worker cleanup and bounded cache")
	var queue = BuildQueue.new()
	var built: Array[Vector2i] = []
	queue.refresh({Vector2i(2,0):{},Vector2i.ZERO:{},Vector2i(1,0):{}},{},Vector2i.ZERO)
	queue.run(1,0,Time.get_ticks_usec(),func(cell: Vector2i) -> void: built.append(cell))
	check(built==[Vector2i.ZERO] and queue.pending.size()==2,"priority and strict build count")
	queue.run(5,1,Time.get_ticks_usec()-10,func(cell: Vector2i) -> void: built.append(cell))
	check(queue.last_built==1 and queue.pending.size()==1,"soft time cap still makes progress")
	queue.run(0,0,Time.get_ticks_usec(),func(cell: Vector2i) -> void: built.append(cell))
	check(queue.last_built==0,"zero budget")
	var cache = NodeCache.new(2)
	var a = Node3D.new()
	var b = Node3D.new()
	var c = Node3D.new()
	cache.store(Vector2i.ZERO,a)
	cache.store(Vector2i(1,0),b)
	check(cache.take(Vector2i.ZERO)==a and cache.hits==1,"reuse same node")
	a.free()
	cache.store(Vector2i(2,0),c)
	cache.store(Vector2i(3,0),Node3D.new())
	check(cache.entries.size()==2 and not is_instance_valid(b) and cache.evictions==1,"bounded cache evicts oldest")
	cache.clear()
	check(cache.entries.is_empty() and not is_instance_valid(c),"cache cleanup")
	var origin = Origin.new()
	var p = Vector2(-1025.25,2304.5)
	var shift: Vector2 = origin.recenter(p)
	check(origin.to_world(p-shift).is_equal_approx(p),"preserve world position at negative coordinates")
	check((p-shift).length()<46.0 and origin.shifts==1,"local position bounded")
	check(origin.chunk_local(origin.origin_cell)==Vector3.ZERO,"integer origin grid")
	check(DetailPolicy.tier(Vector2i.ZERO,Vector2i.ZERO)==0 and DetailPolicy.tier(Vector2i(1,-1),Vector2i.ZERO)==1 and DetailPolicy.tier(Vector2i(-2,0),Vector2i.ZERO)==2,"three detail tiers")
	# Regression: crossing the grid line must not change visible content.
	var left = Vector2(31.95,16.0)
	var right = Vector2(32.05,16.0)
	for cell in [Vector2i.ZERO,Vector2i(1,0),Vector2i(0,1),Vector2i(1,1),Vector2i(0,-1),Vector2i(1,-1)]:
		check(DetailPolicy.visual_tier(cell,left)==DetailPolicy.NEAR and DetailPolicy.visual_tier(cell,right)==DetailPolicy.NEAR,"detail stable across chunk boundary "+str(cell))
	check(DetailPolicy.visual_tier(Vector2i(-1,-1),Vector2(-0.05,-0.05))==DetailPolicy.NEAR and DetailPolicy.visual_tier(Vector2i(-1,-1),Vector2(0.05,0.05))==DetailPolicy.NEAR,"negative-coordinate boundary stable")
	check(DetailPolicy.visual_tier(Vector2i.ZERO,Vector2(69,16),DetailPolicy.NEAR)==DetailPolicy.NEAR,"near hysteresis holds after threshold")
	check(DetailPolicy.visual_tier(Vector2i.ZERO,Vector2(69,16),DetailPolicy.MEDIUM)==DetailPolicy.MEDIUM,"hysteresis prevents re-entry flicker")
	check(DetailPolicy.visual_tier(Vector2i.ZERO,Vector2(80,16),DetailPolicy.NEAR)==DetailPolicy.MEDIUM,"distant content can still simplify")
	check(DetailPolicy.protected_radius(21.5,2.4)>DetailPolicy.protected_radius(21.5,1.7),"ultrawide camera protects larger area")
	var world = WorldModel.new(194,1)
	var presenter = Presenter.new()
	root.add_child(presenter)
	presenter.setup(world)
	var start = Vector2(16,16)
	presenter.sync_at(start,9)
	var built_count: int = presenter.queue.total_built
	presenter.sync_at(start,2)
	check(presenter.queue.last_built==0 and presenter.queue.total_built==built_count,"steady-state streaming skips rebuild")
	var visibility_before: Dictionary = presenter.visibility_stats(start)
	presenter.set_quality(0,true)
	var visibility_after: Dictionary = presenter.visibility_stats(start)
	check(visibility_before.cover_instances==visibility_after.cover_instances and presenter.geometry_quality==2,"automatic quality never removes visible ground cover")
	check(visibility_after.protected_misses==0,"protected camera area stays full detail")
	presenter.set_quality(0,false)
	check(presenter.geometry_quality==0,"explicit low setting still reduces geometry")
	presenter.set_quality(2,false)
	var saved: Node3D = presenter.presented[Vector2i.ZERO]
	presenter.sync_at(Vector2(31.9,16),2)
	var tier_before: int = int(saved.get_meta("lod"))
	presenter.sync_at(Vector2(32.1,16),3)
	check(int(saved.get_meta("lod"))==tier_before and tier_before==DetailPolicy.NEAR,"actual presenter retains detail across edge")
	presenter.sync_at(start,3)
	var before: Node3D = presenter.presented[Vector2i(-1,0)]
	presenter.sync_at(Vector2(48,16),3)
	check(before.get_parent()==null and presenter.cache.entries.size()<=presenter.cache.capacity,"detached cache and bounded memory")
	presenter.sync_at(start,3)
	check(presenter.presented[Vector2i(-1,0)]==before and presenter.presented[Vector2i.ZERO]==saved,"real chunk reuse on revisit")
	# A Windows tick can run three stages, but cached promotions still obey the caller's count.
	presenter.sync_at(Vector2(48,16),3)
	world.stream(start,9)
	presenter.enable_prediction(true)
	presenter.sync_at(start,1)
	check(presenter.queue.last_built==1 and presenter.queue.pending.size()==2,"cached desktop promotions respect one-chunk budget")
	presenter.enable_prediction(false)
	presenter.sync_at(start,3)
	var cover_found: bool = false
	for cell in presenter.presented:
		var chunk: Node3D = presenter.presented[cell]
		for node in chunk.get_children():
			if node.has_meta("ground_cover"):
				presenter.apply_lod(cell,0)
				var grass: MultiMeshInstance3D = node.batches["grass"]
				if grass.multimesh.instance_count==0: continue
				check(node.get_child_count()<=7 and node.get_child_count()>=4 and grass.multimesh.visible_instance_count==grass.multimesh.instance_count,"bounded cover batches with imported accents")
				presenter.apply_lod(cell,1)
				check(grass.multimesh.visible_instance_count<grass.multimesh.instance_count,"medium cover density reduced")
				presenter.apply_lod(cell,2)
				check(grass.multimesh.visible_instance_count==0 and not grass.visible,"far cover culled")
				check(not node.batches.litter.visible,"far litter culled")
				cover_found = true
				break
		if cover_found: break
	check(cover_found,"ground cover sample available")
	var found: bool = false
	for cell in presenter.presented:
		var chunk: Node3D = presenter.presented[cell]
		for node in chunk.get_children():
			if node.has_meta("tree_crowns_batch"):
				var crown: MultiMeshInstance3D = node
				presenter.apply_lod(cell,0)
				var near_mesh: Mesh = crown.multimesh.mesh
				presenter.apply_lod(cell,2)
				check(crown.multimesh.mesh!=near_mesh and crown.multimesh.mesh==presenter.crown_far,"instanced tree mesh LOD changes")
				var bodies: int = 0
				var batches: int = 0
				for child in chunk.get_children():
					if child.has_meta("tree_collision") and child is StaticBody3D: bodies += child.get_child_count()
					if child.has_meta("tree_crowns_batch") or child.has_meta("tree_lobes_batch") or child.has_meta("tree_trunks_batch"): batches += 1
				check(bodies==chunk.get_meta("trees").size(),"LOD preserves every tree collision")
				check(batches<=8,"at most eight fallback tree draw batches per chunk")
				found = true
				break
		if found: break
	check(found,"tree sample available")
	var far = Vector2(10016,-10000)
	var local: Vector2 = presenter.origin.to_local(far)
	var displacement: Vector2 = presenter.recenter(local)
	check(presenter.origin.to_world(local-displacement).is_equal_approx(far),"presenter rebase preserves position")
	presenter.sync_at(far,2)
	check(presenter.presented.size()==2 and presenter.queue.last_built<=2,"teleport respects budget")
	for i in range(5): presenter.sync_at(far,2)
	var center: Vector2i = WorldModel.cell_at(far)
	check(presenter.presented.size()==9 and presenter.presented[center].position==presenter.origin.chunk_local(center),"distant terrain uses local coordinates")
	var bounded: bool = true
	for i in range(30):
		var at: Vector2 = far+Vector2(i*32,-i*32)
		presenter.sync_at(at,2)
		if presenter.presented.size()>9 or presenter.cache.entries.size()>presenter.cache.capacity or presenter.queue.last_built>2:
			bounded = false
			break
	check(bounded,"streaming stress bounds")
	print("Streaming metrics (microseconds, CI only): last=",presenter.queue.last_usec," peak=",presenter.queue.peak_usec," built=",presenter.queue.total_built," cache hits=",presenter.cache.hits)
	# A full speculative cache must not create and evict the same data forever.
	presenter.enable_prediction(true)
	for i in range(Prediction.LIMIT): presenter.prediction.ready[Vector2i(-999,i)] = {"test":true}
	presenter.queue.pending.clear()
	presenter.predict(Vector2(16,16),Vector2.RIGHT)
	check(presenter.prediction.worker==null and presenter.prediction.ready.size()==Prediction.LIMIT,"full prediction cache does not churn")
	presenter.prediction.ready.clear()
	presenter.enable_prediction(false)
	# Stage a new cell from a prepared data bundle; publish only on completion.
	var stage_cell = Vector2i(900,900)
	world.load_cell(stage_cell)
	presenter.prediction.ready[stage_cell] = Prediction.prepare(world.world_seed,stage_cell)
	presenter.queue.pending.assign([stage_cell])
	check(presenter.advance_stage() and not presenter.presented.has(stage_cell),"incomplete chunk is not available")
	for i in range(128):
		if presenter.presented.has(stage_cell): break
		presenter.advance_stage()
	check(presenter.presented.has(stage_cell) and presenter.staged.is_empty(),"staged terrain publishes when complete")
	var staged_chunk: Node3D = presenter.presented.get(stage_cell)
	if staged_chunk!=null:
		presenter.apply_lod(stage_cell,0)
		for batch in staged_chunk.get_meta("building_cluster_batches",[]): check(batch.visible,"near static facade batching remains active")
		for original in staged_chunk.get_meta("building_cluster_originals",[]): check(not original.visible,"near facade renders exactly once")
		presenter.apply_lod(stage_cell,1)
		for batch in staged_chunk.get_meta("building_cluster_batches",[]): check(batch.visible,"medium cluster batches enabled")
		for original in staged_chunk.get_meta("building_cluster_originals",[]): check(not original.visible,"no duplicate rendering in cluster mode")
	# Repeated relocation with real staged builds and a bounded data cache.
	presenter.enable_prediction(true)
	var bounded_stages: bool = true
	for i in range(12):
		var at = Vector2(16000+i*64,-16000)
		presenter.sync_at(at,1,2000)
		for j in range(4):
			presenter.sync_at(at,1,2000)
			await process_frame
		if presenter.presented.size()>9 or presenter.cache.entries.size()>presenter.cache.capacity or presenter.prediction.ready.size()>4 or presenter.staged.size()>6:
			print("STREAM_BOUNDS_FAIL ",JSON.stringify({"presented":presenter.presented.size(),"cached":presenter.cache.entries.size(),"capacity":presenter.cache.capacity,"prepared":presenter.prediction.ready.size(),"staged_fields":presenter.staged.size(),"staged_keys":presenter.staged.keys()}))
			bounded_stages = false
			break
	print("STREAM_BOUNDS ",JSON.stringify({"presented":presenter.presented.size(),"cached":presenter.cache.entries.size(),"capacity":presenter.cache.capacity,"prepared":presenter.prediction.ready.size(),"staged_fields":presenter.staged.size()}))
	check(bounded_stages,"incremental streaming resource counts stay bounded")
	presenter.prediction.stop()
	presenter.queue_free()
	await process_frame
	print("Open world optimization: %d checks, %d failures" % [checks,failures])
	quit(0 if failures==0 else 1)
