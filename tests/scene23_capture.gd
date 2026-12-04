extends SceneTree
const C = preload("res://scripts/open_world/environment/ambient_conditions.gd")
var output: String = "/tmp/scene23"
func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="): output = arg.trim_prefix("--output=")
	call_deferred("run")
func shot(label: String) -> bool:
	for i in range(2): await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	return img!=null and not img.is_empty() and img.save_png(output.path_join(label+".png"))==OK
func run() -> void:
	root.size = Vector2i(960,540)
	DirAccess.make_dir_recursive_absolute(output)
	var scene = load("res://scenes/open_world_exploration.tscn").instantiate()
	root.add_child(scene)
	var start: int = Time.get_ticks_msec()
	while scene.preparing and Time.get_ticks_msec()-start<90000: await process_frame
	if scene.preparing:
		push_error("FAIL: warmup")
		quit(1)
		return
	scene.select_quality(2)
	scene.set_physics_process(false)
	scene.set_process(false)
	var world_pos: Vector2 = scene.presenter.origin.to_world(Vector2(scene.player.position.x,scene.player.position.z))
	scene.camera.size = 18.5
	var ok: bool = true
	for sample in [["01-day",12.0,0],["02-sunset",17.5,0],["03-night",22.0,0],["04-storm",12.0,3]]:
		var hour: float = sample[1]
		var weather: int = sample[2]
		# Pick a deterministic saved-clock time with the requested weather. Use
		# the actual production update path; HUD and light share the same clock.
		var seconds: int = roundi(fposmod(hour-8.0,24.0)*50.0)
		var attempts: int = 0
		while C.weather_at(scene.world_seed,seconds)!=weather and attempts<100:
			seconds += 1200
			attempts += 1
		if C.weather_at(scene.world_seed,seconds)!=weather:
			push_error("FAIL: no weather sample")
			quit(1)
			return
		scene.global_sim.clock.seconds = seconds
		scene.hud_clock = 1.0
		scene.update_view(false)
		scene.ambience.step(0.06,scene.player.position,world_pos,scene.presenter,scene.global_sim.clock.hour(),seconds,0.0,false)
		ok = (await shot(sample[0])) and ok
		print("SCENE23_SAMPLE ",sample[0]," sun=",scene.sun.light_energy," fog=",scene.environment.fog_density," rain=",scene.ambience.rain.multimesh.visible_instance_count)
	print("SCENE23_CAPTURE ",JSON.stringify({"captures":ok,"health":scene.health,"chunks":scene.presenter.presented.size()}))
	scene.queue_free()
	for i in range(5): await process_frame
	quit(0 if ok else 1)
