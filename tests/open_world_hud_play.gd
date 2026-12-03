extends SceneTree
var output: String = ""
var baseline: bool = false
var failures: int = 0
var checks: int = 0
func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="): output = arg.trim_prefix("--output=")
		elif arg=="--baseline": baseline = true
	call_deferred("run")
func check(ok: bool,label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+label)
func key(code: int,down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.pressed = down
	Input.parse_input_event(e)
func tap(code: int) -> void:
	key(code,true)
	await process_frame
	key(code,false)
	await process_frame
func shot(label: String) -> void:
	if output.is_empty() or DisplayServer.get_name()=="headless": return
	for i in range(2): await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	check(img!=null and not img.is_empty() and img.save_png(output.path_join(label+".png"))==OK,"capture "+label)
func run() -> void:
	root.size = Vector2i(960,540)
	if not output.is_empty(): DirAccess.make_dir_recursive_absolute(output)
	var scene = load("res://scenes/open_world_exploration.tscn").instantiate()
	root.add_child(scene)
	var started: int = Time.get_ticks_msec()
	while scene.preparing and Time.get_ticks_msec()-started<90000: await process_frame
	if scene.preparing:
		push_error("FAIL: warmup timeout")
		quit(1)
		return
	scene.select_quality(2)
	var hud = scene.survival_hud
	var first: Vector3 = scene.player.position
	key(KEY_D,true)
	for i in range(60): await physics_frame
	key(KEY_D,false)
	for i in range(12): await physics_frame
	var travel: float = scene.player.position.distance_to(first)
	check(travel>1.0 and not scene.dead,"real movement")
	await shot("walk")
	print("HUD_SIZE ",hud.header_text.size," column ",hud.hud_column.size)
	if baseline:
		hud.toggle_bag()
		await shot("bag")
		hud.toggle_bag()
		# Capture the existing defect without actually executing menu or interactions.
		await tap(KEY_M)
		scene.set_physics_process(false)
		await tap(KEY_E)
		print("BASELINE_MAP_ACTION ",scene.queued_action)
		await tap(KEY_ESCAPE)
		print("BASELINE_ESCAPE ",scene.queued_action)
	else:
		check(not hud.vitals.food.get_parent().visible and not hud.vitals.water.get_parent().visible,"healthy needs are hidden")
		var quick: Control = hud.get_node("QuickAccess")
		check(hud.get_viewport_rect().encloses(quick.get_global_rect()) and quick.get_global_rect().end.y<=hud.get_viewport_rect().end.y-8.0,"quick bar stays inside viewport with margin")
		scene.survival.needs.thirst = 80.0
		hud.refresh(scene.survival,"",{},0.0)
		check(hud.vitals.water.get_parent().visible,"urgent thirst is visible")
		await shot("warning")
		scene.survival.needs.thirst = 0.0
		hud.refresh(scene.survival,"",{},0.0)
		await tap(KEY_I)
		check(hud.bag.visible and not scene.world_map.visible,"I opens inventory")
		check(hud.vitals.food.get_parent().visible,"inventory exposes complete gauges")
		await shot("bag")
		hud.bag_sections.select(2)
		hud.bag_sections.item_selected.emit(2)
		await process_frame
		await shot("crafting")
		check(not hud.bag_label.visible,"craft category hides unrelated inventory summary")
		await tap(KEY_M)
		check(scene.world_map.visible and not hud.bag.visible,"map replaces inventory")
		scene.set_physics_process(false)
		await tap(KEY_E)
		check(scene.queued_action=="","map blocks loot shortcut")
		await tap(KEY_1)
		check(scene.queued_action=="","map blocks quick item shortcut")
		await shot("map")
		await tap(KEY_ESCAPE)
		check(not scene.world_map.visible and scene.queued_action=="","Escape closes map, not game")
		await tap(KEY_I)
		await tap(KEY_ESCAPE)
		check(not hud.bag.visible and scene.queued_action=="","Escape closes bag, not game")
		await tap(KEY_E)
		check(scene.queued_action=="loot","gameplay interaction restored")
		scene.queued_action = ""
		scene.set_physics_process(true)
		var next: Vector3 = scene.player.position
		key(KEY_D,true)
		for i in range(60): await physics_frame
		key(KEY_D,false)
		check(scene.player.position.distance_to(next)>1.0,"movement restored after closing UI")
	print("HUD_PLAY ",JSON.stringify({"baseline":baseline,"travel_m":travel,"checks":checks,"failures":failures,"hp":scene.health}))
	scene.queue_free()
	for i in range(12): await process_frame
	if DisplayServer.get_name()!="headless": await create_timer(0.25).timeout
	quit(0 if failures==0 else 1)
