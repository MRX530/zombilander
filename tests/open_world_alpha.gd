extends SceneTree
const FireScar = preload("res://scripts/open_world/terrain/fire_scar.gd")
const Room = preload("res://scripts/open_world/survival/interior_room.gd")
const InteriorTypes = preload("res://scripts/open_world/survival/interior_types.gd")
const InteriorState = preload("res://scripts/open_world/survival/interior_state.gd")
const Gathering = preload("res://scripts/open_world/survival/resource_gathering.gd")
const Touch = preload("res://scripts/open_world/exploration_touch.gd")
const ScreenInput = preload("res://scripts/open_world/exploration_input.gd")
const Conditions = preload("res://scripts/open_world/environment/ambient_conditions.gd")
var failures: int = 0
func check(ok: bool,message: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: "+message)
func _initialize() -> void:
	call_deferred("run")
func verify_interiors() -> void:
	check(InteriorTypes.classify({"id":"building:0:0:0","kind":"shop","zone_id":"clinica"})=="pharmacy","clinic district shop is identifiable as pharmacy")
	check(InteriorTypes.classify({"id":"building:0:0:1","kind":"warehouse","zone_id":"clinica"})=="clinic","clinic district warehouse gains clinic interior")
	for kind in InteriorTypes.LABELS:
		var room := Room.new()
		root.add_child(room)
		room.setup(Vector3.ZERO,kind)
		var items: Array = []
		for entry in room.containers:
			check(entry.slot in InteriorState.SLOTS,"container slot can be saved: "+entry.slot)
			items.append_array(entry.items)
		items.sort()
		var expected: Array = Gathering.ITEMS.duplicate()
		expected.sort()
		check(room.containers.size()==3 and items==expected,"complete inventory partitions: "+kind)
		room.queue_free()

func run() -> void:
	var scar := FireScar.new()
	root.add_child(scar)
	scar.setup({"id":"test","height":3.0,"facing":Vector2.RIGHT,"footprint":Vector2(5,6)})
	scar.set_burning(true)
	scar._process(0.12)
	check(scar.plumes.size()==5 and is_instance_valid(scar.ember),"visible fires use a bounded plume")
	scar.set_burning(false)
	check(scar.plumes.is_empty() and scar.get_child_count()>=6,"extinguishing keeps the scorch marks")
	scar.queue_free()
	verify_interiors()
	check(ProjectSettings.get_setting("application/run/main_scene")=="res://scenes/main_menu.tscn","launcher default")
	var menu = load("res://scenes/main_menu.tscn").instantiate()
	root.add_child(menu)
	check(menu.feedback!=null,"launcher ready")
	menu.free()
	var scene = load("res://scenes/open_world_exploration.tscn").instantiate()
	root.add_child(scene)
	scene.set_physics_process(false)
	check(scene.player_visual!=null and scene.touch!=null,"player model and touch adapter")
	check(scene.player_visual.gait_calibrated and scene.player_visual.gait_walk_reference>0.0 and scene.player_visual.gait_run_reference>0.0,"authored gait measured")
	# Hold the forward neighbor cold without editing world state or physics.
	var neighbor := Vector2i(1,0)
	var old_neighbor: Variant = scene.presenter.presented.get(neighbor)
	scene.presenter.presented.erase(neighbor)
	var edge := Vector2(31,16)
	var slow: float = scene.stream_speed_limit(Vector3.RIGHT*3.2,1.0/60.0,edge)
	check(slow>0 and slow<1 and scene.survival_hud.streaming_status.visible,"cold edge slows with visible feedback")
	check(scene.stream_speed_limit(Vector3.LEFT*3.2,1.0/60.0,edge)==1.0,"turning away immediately restores speed")
	var diagonal := Vector3(1,0,1).normalized()*3.2
	check(scene.stream_speed_limit(diagonal,1.0/60.0,Vector2(31.66,31.4))<0.1,"diagonal sweep catches an unloaded side cell between two ready cells")
	scene.driving = true
	scene.player.rotation.y = PI*0.5
	var drive_limit: float = scene.stream_speed_limit(Vector3.RIGHT*9.0,1.0/60.0,Vector2(32.0-preload("res://scripts/open_world/survival/transport.gd").SIZE.z*0.5-0.1,16))
	check(drive_limit>0.0 and drive_limit<0.1,"turned vehicle brakes for its leading bumper")
	scene.driving = false
	scene.player.rotation.y = 0.0
	scene.presenter.presented[neighbor] = old_neighbor
	check(scene.stream_speed_limit(Vector3.RIGHT*3.2,1.0/60.0,edge)==1.0 and not scene.survival_hud.streaming_status.visible,"ready neighbor restores full input")
	var heading_before: float = scene.player.rotation.y
	scene.player.face_motion(Vector2.RIGHT,Vector2.LEFT,false,1.0)
	check(absf(angle_difference(scene.player.rotation.y,-PI*0.5))<0.001,"running faces movement instead of mouse")
	scene.player.face_motion(Vector2.RIGHT,Vector2.LEFT,true,1.0/60.0)
	check(absf(angle_difference(scene.player.rotation.y,PI*0.5))<0.001,"committed combat faces locked aim immediately")
	scene.player.rotation.y = heading_before
	var motor = scene.player.motion
	motor.reset()
	for i in range(60): motor.step(Vector3.RIGHT,false,1.0/60.0,scene.player.WALK_SPEED,scene.player.RUN_SPEED,scene.player.ACCELERATION,scene.player.BRAKING,scene.player.TURN_ACCELERATION)
	check(is_equal_approx(motor.velocity.length(),scene.player.WALK_SPEED),"open-world walk speed")
	for i in range(60): motor.step(Vector3.RIGHT,true,1.0/60.0,scene.player.WALK_SPEED,scene.player.RUN_SPEED,scene.player.ACCELERATION,scene.player.BRAKING,scene.player.TURN_ACCELERATION)
	check(is_equal_approx(motor.velocity.length(),scene.player.RUN_SPEED),"open-world sprint speed")
	motor.reset()
	check(scene.ambience.rain.multimesh.instance_count<=96 and scene.ambience.dust.multimesh.instance_count<=22,"bounded weather particle pools")
	check(Conditions.daylight(12.0)>0.99 and Conditions.daylight(0.0)==0.0,"daylight profile")
	var kinds: Dictionary = {}
	for i in range(100):
		var weather: int = Conditions.weather_at(194,i*150)
		kinds[weather] = true
		check(weather==Conditions.weather_at(194,i*150+149),"weather stable over period")
	check(kinds.size()==4,"weather variety")
	var before_noise: Array = scene.world.sounds.duplicate(true)
	scene.ambience.step(0.1,scene.player.position,Vector2(16,16),scene.presenter,12.0,0,0.0,false)
	check(scene.world.sounds==before_noise,"ambient audio does not emit gameplay noise")
	check(scene.wildlife.animals.size()<=12,"bounded wildlife population")
	var t: Touch = scene.touch
	t.set_active(true)
	check(t.begin(1,t.move_center),"move touch captured")
	check(t.begin(2,t.aim_center),"simultaneous aim")
	check(t.move_axis==Vector2.ZERO and t.aim_axis==Vector2.ZERO,"floating sticks start neutral")
	t.drag(1,t.move_origin+Vector2(t.radius,0))
	t.drag(2,t.aim_origin+Vector2(0,-t.radius))
	check(t.move_axis.x>0.9 and t.aim_axis.y<-0.9,"independent sticks")
	check(not t.fire_held,"aim alone does not attack")
	check(t.begin(3,t.fire_zone.get_center()) and t.fire_held,"dedicated attack")
	t.end(3)
	check(not t.fire_held,"attack release")
	check(t.wants_fire(),"short tap survives release until physics consumes it")
	t.consume_fire()
	check(not t.wants_fire(),"tap consumed exactly once")
	var origin: Vector3 = scene.player.position
	check(is_equal_approx(scene.camera.size,scene.EXTERIOR_CAMERA_SIZE),"exterior camera framing")
	var center: Vector2 = scene.camera.unproject_position(origin)
	for axis in [Vector2.RIGHT,Vector2.LEFT,Vector2.UP,Vector2.DOWN,Vector2(1,-1).normalized(),Vector2(-1,1).normalized()]:
		var world: Vector3 = ScreenInput.world_direction(scene.camera,axis)
		var projected: Vector2 = scene.camera.unproject_position(origin+world)-center
		check(projected.normalized().dot(axis)>0.995,"camera projection matches "+str(axis))
	check(absf(ScreenInput.world_direction(scene.camera,Vector2(0.3,0)).length()-0.3)<0.001,"analog magnitude preserved")
	check(t.begin(4,t.run_zone.get_center()) and t.run_held,"hold sprint")
	t.end(4)
	check(not t.run_held,"release sprint")
	check(scene.survival_hud.toggle.icon!=null,"backpack icon")
	var hud = scene.survival_hud
	check(hud.vitals.size()==6 and is_equal_approx(hud.vitals.hp.value,scene.health),"survival gauges and noise indicator")
	scene.world.noise.report_player(Vector2.ZERO,"horn")
	hud.refresh_noise(scene.world.noise.player_signal())
	check(hud.vitals.noise.value==52.0 and "claxon" in hud.vital_labels.noise.text,"noise HUD uses the actual hearing radius")
	scene.world.noise.advance(3.0)
	hud.refresh_noise(scene.world.noise.player_signal())
	check(hud.vitals.noise.value==0.0,"noise HUD returns to quiet after expiry")
	if not hud.mobile_mode:
		check(hud.quick_buttons.size()==5 and hud.minimap!=null,"desktop quickbar and map")
		hud.refresh(scene.survival,"",{},0.0)
		check(hud.quick_buttons.food.disabled==(scene.survival.inventory.count("food")==0),"quickbar uses inventory")
		hud.refresh_map(Vector2(48,48),Vector2.UP,scene.presenter,scene.survival.refuge.camps)
		check(hud.minimap.mouse_filter==Control.MOUSE_FILTER_IGNORE,"map does not intercept combat input")
		hud.map_interior()
		check(hud.minimap.indoors,"map interior state")
	check(scene.status.get_parent()==scene.survival_hud.header_text and scene.status.mouse_filter==Control.MOUSE_FILTER_IGNORE,"status consolidated into non-blocking header")
	check(scene.survival_hud.hud_column.size.x<=420.0 and scene.survival_hud.bag_scroll.follow_focus,"bounded backpack layout")
	t.end(1)
	check(t.move_axis==Vector2.ZERO and t.aim_axis.length()>0.9,"independent release")
	t.end(2)
	check(t.remembered_aim.length()>0.9,"released aim remembered briefly")
	t.advance(0.5)
	check(t.remembered_aim==Vector2.ZERO,"aim grace expires")
	t.begin(3,t.fire_zone.get_center())
	t.set_active(false)
	check(not t.wants_fire(),"disable discards queued attack")
	check(t.aim_axis==Vector2.ZERO and t.move_id==Touch.NONE,"clear disabled input")
	# Application focus loss must not allow simulation or buffered attacks.
	scene.desktop_fire_held = true
	scene.desktop_fire_buffer = 0.2
	scene.player.motion.velocity = Vector3.RIGHT*3.0
	scene.queued_action = "loot"
	var focus_clock: int = scene.global_sim.clock.seconds
	var focus_position: Vector3 = scene.player.position
	scene._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	scene._physics_process(0.25)
	check(scene.focus_lost and scene.global_sim.clock.seconds==focus_clock and scene.player.position==focus_position,"focus loss freezes gameplay")
	check(not scene.desktop_fire_held and scene.desktop_fire_buffer==0.0 and scene.queued_action=="" and scene.player.motion.velocity==Vector3.ZERO,"focus loss clears buffered actions and momentum")
	scene._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	scene._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	check(scene.application_paused,"focus gain does not override application suspension")
	scene._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	check(not scene.focus_lost and not scene.application_paused,"resume clears suspension")
	# Actual exterior-to-interior path on the current generated world.
	var entrance_id: String = ""
	for id in scene.humans.supplies.active:
		var candidate: Dictionary = scene.humans.supplies.active[id]
		if candidate.kind=="house":
			entrance_id = id
			break
	if entrance_id=="" and not scene.humans.supplies.active.is_empty(): entrance_id = scene.humans.supplies.active.keys()[0]
	check(entrance_id!="","at least one generated building is accessible")
	if entrance_id!="":
		var entry_data: Dictionary = scene.humans.supplies.active[entrance_id]
		var entry_point: Vector2 = entry_data.position
		var local_entry: Vector2 = scene.presenter.origin.to_local(entry_point)
		scene.player.position = Vector3(local_entry.x,scene.presenter.field.height_at(entry_point.x,entry_point.y)+0.15,local_entry.y)
		check(scene.enter_interior(entry_point),"real building can be entered from front facade")
		if is_instance_valid(scene.interior):
			var local_inside: Vector3 = scene.interior.to_local(scene.player.position)
			check(scene.interior_site==entrance_id and scene.interior_encounter.routes.free_point(Vector2(local_inside.x,local_inside.z),0.32),"inside arrives at clear point")
			scene.leave_interior()
			check(not is_instance_valid(scene.interior) and scene.interior_site=="","real building can be exited")
	# Death freezes logical time, clears controls, and exposes recovery buttons.
	scene.save_store.path = "user://ow_death_missing_%d.sav" % Time.get_ticks_usec()
	t.set_active(true)
	t.begin(9,t.move_center)
	scene.health = 0.0
	scene.enter_death()
	check(scene.dead and scene.death_screen.visible,"death modal visible")
	check(not t.enabled and t.move_id==Touch.NONE,"death clears touch controls")
	check(scene.death_screen.load_button.disabled and not scene.death_screen.new_button.disabled and not scene.death_screen.menu_button.disabled,"recovery choices without save")
	var before_clock: int = scene.global_sim.clock.seconds
	scene._physics_process(0.25)
	check(scene.global_sim.clock.seconds==before_clock,"death freezes simulation")
	check(not scene.save_game(Vector2(16,16)),"dead state cannot overwrite save")
	scene.death_screen.choose("new")
	check(scene.death_screen.confirming and not scene.loading,"new game requires confirmation")
	scene.free()
	print("OW10 alpha integration failures: ",failures)
	quit(0 if failures==0 else 1)
