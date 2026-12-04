extends SceneTree
## Integrated desktop release gate. Real input, scene reload and physical approach.
const Screen = preload("res://scripts/open_world/exploration_input.gd")
const Store = preload("res://scripts/open_world/persistence/save_store.gd")
const SAVE = "user://int1910-release-test.sav"
var scene: Node3D
var failures: int = 0
var checks: int = 0
var output: String = ""
var pressed: Array[int] = []
func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="): output = arg.trim_prefix("--output=")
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
func keys(wanted: Array[int]) -> void:
	for code in pressed:
		if not wanted.has(code): key(code,false)
	for code in wanted:
		if not pressed.has(code): key(code,true)
	pressed = wanted
func tap(code: int) -> void:
	key(code,true)
	await process_frame
	await physics_frame
	key(code,false)
	await process_frame
	for i in range(3): await physics_frame
func position_world() -> Vector2:
	return scene.presenter.origin.to_world(Vector2(scene.player.position.x,scene.player.position.z))
func ready_world() -> bool:
	var started: int = Time.get_ticks_msec()
	while (not is_instance_valid(current_scene) or current_scene.preparing) and Time.get_ticks_msec()-started<90000: await process_frame
	if not is_instance_valid(current_scene) or current_scene.preparing: return false
	scene = current_scene
	return true
func shot(label: String) -> void:
	if output.is_empty() or DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	check(img!=null and not img.is_empty() and img.save_png(output.path_join(label+".png"))==OK,"capture "+label)
func approach(goal: Vector2,max_steps: int) -> bool:
	var axes: Array[Vector2] = [Vector2.RIGHT,Vector2.LEFT,Vector2.UP,Vector2.DOWN,Vector2(1,1),Vector2(1,-1),Vector2(-1,1),Vector2(-1,-1)]
	for i in range(max_steps):
		var p: Vector2 = position_world()
		if p.distance_to(goal)<0.65:
			keys([])
			return true
		var best: float = -INF
		var wanted: Array[int] = []
		for axis in axes:
			var heading: Vector3 = Screen.world_direction(scene.camera,axis)
			var v: Vector2 = Vector2(heading.x,heading.z).normalized()
			var score: float = p.direction_to(goal).dot(v)
			if score<=best or not scene.zombies.routes.clear_line(p,p+v*0.35): continue
			best = score
			wanted.clear()
			if axis.x!=0.0: wanted.append(KEY_D if axis.x>0.0 else KEY_A)
			if axis.y!=0.0: wanted.append(KEY_S if axis.y>0.0 else KEY_W)
		keys(wanted)
		await physics_frame
	keys([])
	return position_world().distance_to(goal)<1.0
func run() -> void:
	root.size = Vector2i(640,360)
	if not output.is_empty(): DirAccess.make_dir_recursive_absolute(output)
	for suffix in ["",".tmp",".bak"]: DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE+suffix))
	var error: Error = change_scene_to_file("res://scenes/open_world_exploration.tscn")
	if error!=OK or not await ready_world():
		push_error("FAIL: release warmup")
		quit(1)
		return
	scene.select_quality(2)
	scene.save_store = Store.new(SAVE)
	var origin: Vector2 = position_world()
	keys([KEY_D])
	for i in range(60): await physics_frame
	keys([])
	for i in range(10): await physics_frame
	check(position_world().distance_to(origin)>1.0,"real walking")
	await tap(KEY_I)
	check(scene.survival_hud.bag.visible,"inventory opens")
	await tap(KEY_M)
	check(scene.world_map.visible and not scene.survival_hud.bag.visible,"map replaces inventory")
	await tap(KEY_ESCAPE)
	check(not scene.world_map.visible,"escape closes map")
	var here: Vector2 = position_world()
	var selected: String = ""
	var goal: Vector2 = Vector2.ZERO
	var distance: float = INF
	for id in scene.humans.supplies.active:
		var info: Dictionary = scene.humans.supplies.active[id]
		if info.interior_kind!="house" or scene.survival.interiors.door(id)=="barred": continue
		var at: Vector2 = info.position
		if here.distance_to(at)<distance and scene.zombies.routes.clear_line(here,at):
			selected = id
			goal = at
			distance = here.distance_to(at)
	print("RELEASE_ENTRANCE ",selected," distance=",distance," from=",here," goal=",goal)
	check(not selected.is_empty(),"reachable existing house")
	if not selected.is_empty():
		check(await approach(goal,900),"walk to real entrance without teleportation")
		check(scene.humans.supplies.entry_nearby(position_world())==selected,"front entrance reachable")
		await shot("entrance")
		await tap(KEY_G)
		for i in range(90):
			if is_instance_valid(scene.interior) and not scene.changing_interior: break
			await physics_frame
		check(is_instance_valid(scene.interior) and scene.interior_site==selected,"G enters house")
		if is_instance_valid(scene.interior):
			check(scene.survival_hud.minimap.indoors and not scene.survival_hud.map_panel.visible,"interior never shows stale outside minimap")
			check(not scene.status.text.contains("E / G: entrar") and not scene.survival_hud.zone_status.visible,"interior prompt replaces exterior status immediately")
			await shot("inside")
			await tap(KEY_G)
			for i in range(90):
				if not is_instance_valid(scene.interior) and not scene.changing_interior: break
				await physics_frame
			check(not is_instance_valid(scene.interior),"G exits house")
			check(not scene.survival_hud.minimap.indoors and scene.survival_hud.zone_status.visible,"exterior HUD restored")
	var saved: Vector2 = position_world()
	var food: int = scene.survival.inventory.count("food")
	var water: int = scene.survival.inventory.count("water")
	var health: float = scene.health
	var clock: int = scene.global_sim.clock.seconds
	await tap(KEY_F2)
	var save_start: int = Time.get_ticks_msec()
	while not FileAccess.file_exists(SAVE) and Time.get_ticks_msec()-save_start<5000: await process_frame
	check(FileAccess.file_exists(SAVE),"F2 creates validated save")
	var old_scene: int = scene.get_instance_id()
	var stored: Dictionary = scene.save_store.load_valid(scene.living_save)
	check(not stored.is_empty(),"on-disk save readable")
	keys([KEY_A])
	for i in range(40): await physics_frame
	keys([])
	check(position_world().distance_to(saved)>0.5,"position changed after saving")
	await tap(KEY_F3)
	var started: int = Time.get_ticks_msec()
	while (not is_instance_valid(current_scene) or current_scene.get_instance_id()==old_scene) and Time.get_ticks_msec()-started<90000: await process_frame
	if not await ready_world():
		push_error("FAIL: reload warmup")
		quit(1)
		return
	check(scene.get_instance_id()!=old_scene and not is_instance_id_valid(old_scene),"F3 recreates scene and frees old scene")
	check(position_world().distance_to(saved)<0.5,"saved world position restored")
	check(scene.survival.inventory.count("food")==food and scene.survival.inventory.count("water")==water,"inventory restored")
	check(absf(scene.health-health)<0.1 and absi(scene.global_sim.clock.seconds-clock)<=2,"health and world clock restored")
	if not selected.is_empty(): check(scene.survival.interiors.explored.has(selected),"explored house remains discovered after reload")
	await shot("reloaded")
	print("RELEASE_PLAY ",JSON.stringify({"checks":checks,"failures":failures,"site":selected,"saved_world":str(saved),"loaded_world":str(position_world()),"hp":scene.health,"clock":scene.global_sim.clock.seconds,"food":food,"water":water}))
	current_scene.queue_free()
	for i in range(12): await process_frame
	if DisplayServer.get_name()!="headless": await create_timer(0.5).timeout
	for suffix in ["",".tmp",".bak"]: DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE+suffix))
	quit(0 if failures==0 else 1)
