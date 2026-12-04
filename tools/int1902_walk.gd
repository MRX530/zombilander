extends SceneTree
## Same physical inputs for every build. No teleportation or invulnerability.
var scene: Node3D
var pressed: int = 0
var output: String = ""
var steps: int = 1800
var staged: bool = false
func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="): output = arg.trim_prefix("--output=")
		elif arg.begins_with("--steps="): steps = maxi(1,int(arg.trim_prefix("--steps=")))
		elif arg=="--staged": staged = true
	call_deferred("run")
func key(code: int) -> void:
	if pressed==code: return
	if pressed!=0:
		var old := InputEventKey.new()
		old.physical_keycode = pressed
		old.pressed = false
		Input.parse_input_event(old)
	pressed = code
	if code!=0:
		var e := InputEventKey.new()
		e.physical_keycode = code
		e.pressed = true
		Input.parse_input_event(e)
func shot(name_value: String) -> void:
	if output.is_empty() or DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	if img!=null and not img.is_empty(): img.save_png(output.path_join(name_value+".png"))
func run() -> void:
	if not output.is_empty(): DirAccess.make_dir_recursive_absolute(output)
	root.size = Vector2i(640,360)
	scene = load("res://scenes/open_world_exploration.tscn").instantiate()
	var warm_start: int = Time.get_ticks_msec()
	root.add_child(scene)
	while scene.preparing and Time.get_ticks_msec()-warm_start<90000: await process_frame
	if scene.preparing:
		push_error("FAIL: warmup timeout")
		quit(1)
		return
	scene.select_quality(2)
	if staged: scene.presenter.enable_prediction(true)
	await shot("start")
	var warmup: int = Time.get_ticks_msec()-warm_start
	var last: Vector2 = scene.presenter.origin.to_world(Vector2(scene.player.position.x,scene.player.position.z))
	var total: float = 0.0
	var cells: Dictionary = {}
	var samples: Array[float] = []
	var unpresented: int = 0
	var built: int = scene.presenter.queue.total_built
	scene.presenter.queue.peak_usec = 0
	scene.presenter.stage_peak_usec = 0
	var blocked: int = 0
	var max_pending: int = 0
	for i in range(steps):
		key(KEY_D if i<steps/2 else KEY_A)
		var frame: int = Time.get_ticks_usec()
		await physics_frame
		samples.append(float(Time.get_ticks_usec()-frame)/1000.0)
		var p: Vector2 = scene.presenter.origin.to_world(Vector2(scene.player.position.x,scene.player.position.z))
		total += p.distance_to(last)
		last = p
		var cell: Vector2i = scene.world.cell_at(p)
		cells[cell] = true
		if not scene.presenter.presented.has(cell): unpresented += 1
		if scene.survival_hud.streaming_status.visible: blocked += 1
		max_pending = maxi(max_pending,scene.presenter.queue.pending.size())
		if staged and DisplayServer.get_name()=="headless": OS.delay_msec(1)
		if i==steps/2: await shot("middle")
	key(0)
	await shot("end")
	samples.sort()
	var result: Dictionary = {"renderer":DisplayServer.get_name(),"steps":steps,"warmup_ms":warmup,"travel_m":total,"cells":cells.size(),"built":scene.presenter.queue.total_built-built,"unpresented":unpresented,"blocked_steps":blocked,"pending_peak":max_pending,"hp":scene.health,"dead":scene.dead,"p95_wall_ms":samples[floori((samples.size()-1)*0.95)],"max_wall_ms":samples[-1],"stream_peak_ms":scene.presenter.queue.peak_usec/1000.0,"stage_peak_ms":scene.presenter.stage_peak_usec/1000.0,"stage_peak_phase":scene.presenter.stage_peak_phase,"stage_peak_cell":str(scene.presenter.stage_peak_cell),"prediction_hits":scene.presenter.prediction.hits}
	print("STREAM_WALK ",JSON.stringify(result))
	if not output.is_empty():
		var f = FileAccess.open(output.path_join("result.json"),FileAccess.WRITE)
		if f!=null: f.store_string(JSON.stringify(result,"  "))
	scene.queue_free()
	await process_frame
	quit(0 if unpresented==0 and total>5.0 and result.built>0 and not result.dead else 1)
