extends SceneTree
## Reproducible playtest with normal input and real world simulation. No health
## overrides, teleports, population changes, or clock manipulation.
const Screen = preload("res://scripts/open_world/exploration_input.gd")
var scene: Node3D
var output: String = "/tmp/zombilander-audit"
var seconds: int = 600
var pressed: Array[int] = []
var distance: float = 0.0
var blocked: int = 0
var turns: int = 0
var entered: int = 0
var attempted: int = 0
var last: Vector2
var visited: Dictionary = {}
var start_time: int
var steering: Dictionary = {}
var treatment: bool = false
var last_treatment: int = -10
var swings: int = 0
var used_bandages: int = 0
func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="): output = arg.trim_prefix("--output=")
		elif arg=="--treatment": treatment = true
		elif arg.begins_with("--seconds="): seconds = maxi(1,int(arg.trim_prefix("--seconds=")))
	call_deferred("run")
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
	await physics_frame
	key(code,false)
	await physics_frame
func world_pos() -> Vector2:
	return scene.presenter.origin.to_world(Vector2(scene.player.position.x,scene.player.position.z))
func shot(name_value: String) -> void:
	if DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	if img!=null and not img.is_empty(): img.save_png(output.path_join(name_value+".png"))
func steer(p: Vector2,goal: Vector2) -> Array[int]:
	var wanted: Array[int] = []
	var nav = scene.zombies.routes
	var waypoint: Vector2 = nav.waypoint(p,goal,steering)
	var best: float = -INF
	for axis in [Vector2.RIGHT,Vector2.LEFT,Vector2.UP,Vector2.DOWN,Vector2(1,1),Vector2(1,-1),Vector2(-1,1),Vector2(-1,-1)]:
		var heading: Vector3 = Screen.world_direction(scene.camera,axis)
		var v := Vector2(heading.x,heading.z).normalized()
		var score: float = p.direction_to(waypoint).dot(v)
		if score<=best or not nav.clear_line(p,p+v*0.55): continue
		best = score
		wanted = []
		if axis.x!=0.0: wanted.append(KEY_D if axis.x>0 else KEY_A)
		if axis.y!=0.0: wanted.append(KEY_S if axis.y>0 else KEY_W)
	return wanted
func select_goal(p: Vector2) -> Vector2:
	var nav = scene.zombies.routes
	var best: Vector2 = p
	var score: float = -INF
	for i in range(16):
		var q: Vector2 = p+Vector2.from_angle(float(i)*TAU/16.0)*18.0
		if not scene.world.permits(scene.world.cell_at(q)) or nav.blocked_point(q) or not nav.clear_line(p,q): continue
		var value: float = -float(visited.get(scene.world.cell_at(q),0))*30.0+float(posmod(hash([turns,i]),100))/100.0
		if value>score: score=value; best=q
	return best
func run() -> void:
	root.size = Vector2i(640,360)
	DirAccess.make_dir_recursive_absolute(output)
	var err := change_scene_to_file("res://scenes/open_world_exploration.tscn")
	if err!=OK: quit(1); return
	await process_frame
	var started: int = Time.get_ticks_msec()
	while (not is_instance_valid(current_scene) or current_scene.preparing) and Time.get_ticks_msec()-started<120000: await process_frame
	if not is_instance_valid(current_scene) or current_scene.preparing: push_error("FAIL warmup"); quit(1); return
	scene = current_scene
	scene.select_quality(2)
	start_time = Time.get_ticks_msec()
	var clock_start: int = scene.global_sim.clock.seconds
	var p: Vector2 = world_pos()
	last = p
	var goal: Vector2 = select_goal(p)
	var report_at: int = 0
	var last_progress: Vector2 = p
	var stuck: int = 0
	var inside_until: int = -1
	var target_site: String = ""
	var next_house: int = 4
	var next_food: int = 100
	var tick: int = 0
	var path_started: int = 0
	await shot("00-start")
	while not scene.dead and scene.global_sim.clock.seconds-clock_start<seconds:
		await physics_frame
		tick += 1
		if tick%6!=0: continue
		var elapsed: int = scene.global_sim.clock.seconds-clock_start
		p = world_pos()
		if is_instance_valid(scene.interior):
			if inside_until<0:
				entered+=1
				inside_until=elapsed+4
				keys([])
				await shot("interior-%03d"%elapsed)
			if elapsed>=inside_until:
				keys([])
				await tap(KEY_G)
			else:
				if tick%120==0: await tap(KEY_E)
			continue
		if inside_until>=0:
			inside_until=-1
			target_site=""
			next_house=elapsed+85
			goal=select_goal(p)
			last=p
			await shot("exit-%03d"%elapsed)
		distance+=p.distance_to(last)
		last=p
		if elapsed>=report_at:
			visited[scene.world.cell_at(p)]=int(visited.get(scene.world.cell_at(p),0))+1
			print("AUDIT_SAMPLE ",JSON.stringify({"s":elapsed,"pos":str(p),"travel":distance,"hp":scene.health,"chunks":scene.presenter.presented.size(),"humans":scene.human_visuals.actors.size(),"zombies":scene.zombies.actors.size(),"nodes":get_node_count(),"memory_mb":Performance.get_monitor(Performance.MEMORY_STATIC)/1048576.0,"queue_peak_ms":scene.presenter.queue.peak_usec/1000.0,"stage_peak_ms":scene.presenter.stage_peak_usec/1000.0,"bleeding":scene.survival.needs.bleeding,"infection":scene.survival.needs.infection,"blocked":blocked,"entered":entered,"wall_s":(Time.get_ticks_msec()-start_time)/1000.0}))
			await shot("walk-%03d"%elapsed)
			report_at+=30
		if treatment and elapsed-last_treatment>=2 and scene.survival.needs.bleeding>1.0:
			last_treatment=elapsed
			if scene.survival.inventory.count("bandage")>0:
				await tap(KEY_3)
				used_bandages+=1
			elif scene.survival.inventory.count("cloth")>=2: await tap(KEY_4)
		if elapsed>=next_food:
			await tap(KEY_1); await tap(KEY_2); next_food+=150
		if elapsed>=next_house and target_site.is_empty():
			var closest: float = 24.0
			for id in scene.humans.supplies.active:
				var info: Dictionary = scene.humans.supplies.active[id]
				if info.interior_kind!="house" or scene.survival.interiors.door(id)=="barred" or not scene.zombies.routes.clear_line(p,info.position): continue
				if p.distance_to(info.position)<closest:
					closest=p.distance_to(info.position); target_site=id; goal=info.position
			if target_site.is_empty(): next_house=elapsed+10
			else: path_started=elapsed
		if p.distance_to(goal)<0.65:
			if not target_site.is_empty():
				attempted+=1; keys([]); await tap(KEY_G); target_site=""; next_house=elapsed+85
			turns+=1; goal=select_goal(p); steering.clear()
		if tick%60==0:
			if p.distance_to(last_progress)<0.3: stuck+=1; blocked+=1
			else: stuck=0
			last_progress=p
			if stuck>=2 or (not target_site.is_empty() and elapsed-path_started>20):
				target_site=""; turns+=1; goal=select_goal(p); steering.clear(); stuck=0
		var movement: Array[int] = steer(p,goal)
		if treatment and not movement.is_empty() and scene.survival.needs.can_sprint():
			for actor in scene.zombies.actors.values():
				if actor.global_position.distance_to(scene.player.global_position)<4.5:
					movement.append(KEY_SHIFT)
					break
		keys(movement)
		# Swing only at an existing nearby infected; use the normal mouse input.
		if tick%30==0 and not scene.melee.active():
			for actor in scene.zombies.actors.values():
				if actor.global_position.distance_to(scene.player.global_position)>1.85: continue
				var pointer: Vector2 = scene.camera.unproject_position(Vector3(actor.global_position.x,scene.player.global_position.y,actor.global_position.z))
				if not root.get_visible_rect().has_point(pointer): continue
				var motion := InputEventMouseMotion.new(); motion.position=pointer; Input.parse_input_event(motion)
				var e := InputEventMouseButton.new(); e.position=pointer; e.button_index=MOUSE_BUTTON_LEFT; e.pressed=true; Input.parse_input_event(e)
				swings += 1
				await physics_frame
				e.pressed=false; Input.parse_input_event(e)
				break
	keys([])
	await shot("99-end")
	print("AUDIT_END ",JSON.stringify({"requested_s":seconds,"simulated_s":scene.global_sim.clock.seconds-clock_start,"wall_s":(Time.get_ticks_msec()-start_time)/1000.0,"distance_m":distance,"dead":scene.dead,"hp":scene.health,"visited_cells":visited.size(),"entered":entered,"attempted":attempted,"blocked_seconds":blocked,"swings":swings,"bandage_attempts":used_bandages,"combat_skill":scene.survival.skills.combat,"bleeding":scene.survival.needs.bleeding,"infection":scene.survival.needs.infection,"queue_peak_ms":scene.presenter.queue.peak_usec/1000.0,"stage_peak_ms":scene.presenter.stage_peak_usec/1000.0}))
	scene.queue_free()
	for i in range(6): await process_frame
	quit(0)
