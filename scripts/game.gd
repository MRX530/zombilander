extends Node3D

const Rules = preload("res://scripts/rules.gd")
const Arena = preload("res://scripts/arena.gd")
const Visual = preload("res://scripts/character_visual.gd")
const HUD = preload("res://scripts/hud.gd")
const SFX = preload("res://scripts/sfx.gd")
const CombatFX = preload("res://scripts/combat_fx.gd")
var combat_fx: Node3D
var foot_distance: float = 0.0
const Director = preload("res://scripts/wave_director.gd")
const Factions = preload("res://scripts/factions.gd")
const Companions = preload("res://scripts/companions.gd")
const Checkpoint = preload("res://scripts/checkpoint.gd")
const Preferences = preload("res://scripts/preferences.gd")
var preferences = Preferences.new()
var autosave_clock: float = 30.0
const Navigation = preload("res://scripts/navigation.gd")
const FactionWorld = preload("res://scripts/faction_world.gd")
const Armory = preload("res://scripts/armory.gd")
const PlayerMotion = preload("res://scripts/player_motion.gd")
const PlayerView = preload("res://scripts/player_view.gd")
const CombatGeometry = preload("res://scripts/combat_geometry.gd")
const Pattern = preload("res://scripts/attack_pattern.gd")
var melee_clock: float = 0.0
var melee_weapon: int = -1
var melee_direction: Vector3 = Vector3.FORWARD
const AINavigation = preload("res://scripts/ai_navigation.gd")
const EnemyBrain = preload("res://scripts/enemy_brain.gd")
const Survival = preload("res://scripts/survival.gd")
const Defenses = preload("res://scripts/defenses.gd")
const District = preload("res://scripts/district.gd")
var district
var survival = Survival.new()
var defenses = Defenses.new()
var build_kind: int = -1
var build_axis: int = 0
enum Phase { MENU, DAY, NIGHT, DEFEAT, ERROR, VICTORY }
const CAMPAIGN_NIGHTS = 10
var campaign_goal: int = CAMPAIGN_NIGHTS
var tutorial_enabled: bool = true
var tutorial_stage: int = 0
var initial_pickups: int = 0
var kills_at_dusk: int = 0

var arena
var ai_navigation
var player: CharacterBody3D
var visual
var camera: Camera3D
var hud
var touch_controls
var mobile_mode: bool = OS.has_feature("ios") or OS.has_feature("android") or "--touch-preview" in OS.get_cmdline_user_args()
const TouchControls = preload("res://scripts/touch_controls.gd")
var phase = Phase.MENU
var paused = false
var wave: int = 1
var difficulty: int = 1
var wood: int = 3
var metal: int = 2
var kills: int = 0
var house_level: int = 0
var bat_level: int = 0
var player_hp: float = 100
var house_hp: float = 150
var house_max: float = 150
var remaining: float = 35
var pending: int = 0
var wave_plan: Dictionary = {}
var wave_seed: int = 0
var spawn_slot: int = 0
const FACTIONS_ENABLED = false
var factions = Factions.new()
var faction_world
var armory = Armory.new()
var tracers: Array[Dictionary] = []
var companions
var bosses_defeated: int = 0
var checkpoint_path: String = Checkpoint.DEFAULT_PATH
var spawn_clock: float = 0
var attack_clock: float = 0
var enemies: Array[Dictionary] = []
var pickups: Array[Dictionary] = []
var best: int = 0
var rng = RandomNumberGenerator.new()
var message: String = ""
var message_clock: float = 0.0
var models_ready: bool = false
var stamina: float = 100.0
var exhausted: bool = false
const CAMERA_OFFSET = PlayerView.OFFSET
var motion = PlayerMotion.new()
var attack_buffer: float = 0.0
var desktop_attack_held: bool = false
var dodge_requested: bool = false
var attack_release_required: bool = false
var camera_zoom: float = 20.0
var aim_direction: Vector3 = Vector3.FORWARD
var hud_clock: float = 0.0
var player_invulnerability: float = 0.0
var sprinting: bool = false
var audio_feedback
var aim_marker: MeshInstance3D
var traps: Array[Dictionary] = []

func _ready() -> void:
	rng.randomize()
	preferences.load_file()
	checkpoint_path = preferences.slot_path()
	best = load_record()
	arena = Arena.new()
	add_child(arena)
	arena.build()
	ai_navigation = AINavigation.new()
	add_child(ai_navigation)
	audio_feedback = SFX.new()
	add_child(audio_feedback)
	combat_fx = CombatFX.new()
	add_child(combat_fx)
	aim_marker = MeshInstance3D.new()
	var ring = TorusMesh.new()
	ring.inner_radius = 0.15
	ring.outer_radius = 0.21
	aim_marker.mesh = ring
	var aim_mat = StandardMaterial3D.new()
	aim_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	aim_mat.albedo_color = Color("#e0d6ac")
	aim_marker.material_override = aim_mat
	aim_marker.visible = false
	add_child(aim_marker)
	player = CharacterBody3D.new()
	player.name = "Survivor"
	player.position = Vector3(0,0,4)
	var shape = CapsuleShape3D.new()
	shape.height = 1.75
	shape.radius = 0.31
	var collider = CollisionShape3D.new()
	collider.shape = shape
	collider.position.y = 0.875
	player.add_child(collider)
	add_child(player)
	visual = Visual.new()
	player.add_child(visual)
	models_ready = visual.configure(false) and ResourceLoader.exists("res://assets/models/zombie.glb")
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 20
	camera.current = true
	add_child(camera)
	update_camera(0.0,true)
	hud = HUD.new()
	add_child(hud)
	hud.setup(self)
	touch_controls = TouchControls.new()
	hud.add_child(touch_controls)
	touch_controls.setup(self)
	touch_controls.set_enabled(mobile_mode)
	companions = Companions.new()
	add_child(companions)
	companions.setup(self)
	defenses.setup(self)
	district = District.new()
	add_child(district)
	district.setup(self)
	# Scatter only after every district and arena obstacle is registered.
	arena.terrain.populate(Arena.HOUSE,Arena.BENCH,[],district.walls+arena.solid_rects)
	ai_navigation.set_world_rects(district.walls+arena.solid_rects)
	faction_world = FactionWorld.new()
	add_child(faction_world)
	if models_ready and FACTIONS_ENABLED:
		faction_world.setup(self)
	preferences.apply(self)
	if not models_ready:
		phase = Phase.ERROR
		hud.show_error("Faltan los modelos GLB. Descarga el proyecto completo de GitHub Actions o comprueba assets/models.")
	else:
		hud.show_menu(best)

func toggle_touch_preview() -> void:
	if OS.has_feature("mobile"):
		return
	mobile_mode = not mobile_mode
	desktop_attack_held = false
	attack_buffer = 0.0
	attack_release_required = true
	motion.velocity = Vector3.ZERO
	touch_controls.set_enabled(mobile_mode)
	if phase==Phase.MENU:
		hud.show_menu(best)
	else:
		hud.refresh(self)

func select_slot(index: int) -> void:
	if phase!=Phase.MENU: return
	preferences.values.slot = clampi(index,0,2)
	checkpoint_path = preferences.slot_path()
	preferences.save_file()
	hud.show_menu(best)

func start_game(level: int, endless: bool = false) -> void:
	if phase != Phase.MENU or not models_ready:
		return
	difficulty = clampi(level,0,2)
	campaign_goal = 0 if endless else CAMPAIGN_NIGHTS
	tutorial_stage = 0
	initial_pickups = 0
	companions.recruit()
	begin_day()
	attack_release_required = true
	if not save_checkpoint():
		notify("No se pudo guardar el inicio de partida.")
	else:
		# Do not resurrect the replaced campaign through a stale backup.
		var backup = checkpoint_path+".bak"
		if FileAccess.file_exists(backup): DirAccess.remove_absolute(ProjectSettings.globalize_path(backup))
	hud.show_game()
	touch_controls.update_visibility()

func begin_day() -> void:
	phase = Phase.DAY
	combat_fx.clear_corpses()
	remaining = Rules.day_duration(wave)
	wave_seed = rng.randi()
	district.start_day(wave,wave_seed)
	if FACTIONS_ENABLED: factions.advance_day(wave,wave_seed)
	refresh_forecast()
	faction_world.set_day(true)
	spawn_slot = 0
	pending = 0
	stamina = 100.0
	motion.reset()
	attack_buffer = 0.0
	exhausted = false
	sprinting = false
	arena.set_night(false)
	# Keep combat loot until the next preparation phase; replace old day supplies.
	for i in range(pickups.size()-1,-1,-1):
		if not pickups[i].get("loot",false):
			pickups[i]["node"].queue_free()
			pickups.remove_at(i)
	for i in range(12):
		var p = Vector3(rng.randf_range(-15,15),0,rng.randf_range(-15,15))
		if wave==1 and i<4:
			p = [Vector3(1.5,0,6),Vector3(3,0,7),Vector3(-2,0,8),Vector3(-4,0,6)][i]
		if i>=8:
			p = [Vector3(-9,0,8),Vector3(9,0,8),Vector3(-8,0,-9),Vector3(8,0,-9)][i-8]+Vector3(rng.randf_range(-2,2),0,rng.randf_range(-2,2))
		while inside_house(p,1.15) or p.distance_to(Arena.BENCH)<2:
			p = Vector3(rng.randf_range(-15,15),0,rng.randf_range(-15,15))
		var supply = ["food","water","cloth","fuel"][i-8] if i>=8 else ""
		p = Navigation.free_point(p,ai_navigation.all_rects())
		add_pickup(p, i%3==0,false,supply)
	district.apply_weather(0.0,true)
	notify("Recoge recursos. Prepara la casa." if wave == 1 else "Oleada superada. Nuevo día y recompensas recibidas.")

func begin_night() -> void:
	if phase != Phase.DAY or paused:
		return
	phase = Phase.NIGHT
	kills_at_dusk = kills
	remaining = maxf(0.0,remaining)
	build_kind = -1
	wave_plan = Director.make_plan(wave,difficulty,wave_seed,0,[],pressure())
	faction_world.set_day(false)
	pending = wave_plan["kinds"].size()
	spawn_slot = 0
	spawn_clock = 0
	arena.set_night(true)
	district.apply_weather(0.0,true)
	notify("Nivel %d · %s" % [wave,wave_plan.title])

func _notification(what: int) -> void:
	if (what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED) and hud != null and (phase == Phase.DAY or phase == Phase.NIGHT):
		set_paused(true)
		if what==NOTIFICATION_APPLICATION_PAUSED:
			save_checkpoint(true)

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:
		desktop_attack_held = false
		if not mobile_mode:
			attack_release_required = false
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_ESCAPE and (phase==Phase.DAY or phase==Phase.NIGHT):
		set_paused(not paused)
		get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if not mobile_mode and event is InputEventMouseButton and event.pressed and not paused and (phase == Phase.DAY or phase == Phase.NIGHT):
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			camera_zoom = maxf(PlayerView.MIN_ZOOM,camera_zoom-1.5)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			camera_zoom = minf(PlayerView.MAX_ZOOM,camera_zoom+1.5)
		elif event.button_index == MOUSE_BUTTON_LEFT and not hud.blocks_pointer(event.position):
			if build_kind>=0 and phase==Phase.DAY:
				place_selected_build(aim_at_screen(event.position))
				desktop_attack_held = false
				attack_release_required = true
			else:
				attack_release_required = false
				desktop_attack_held = true
				attack_buffer = 0.20
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_L:
				if not paused and phase==Phase.DAY:
					district.interact()
			KEY_I:
				if phase==Phase.DAY or phase==Phase.NIGHT:
					hud.open_survival()
			KEY_H:
				if not paused and phase==Phase.DAY:
					build_kind = (build_kind+1)%3
					notify("Construir "+Defenses.NAMES[build_kind]+": clic en terreno · Y rotar · U cancelar")
			KEY_Y:
				build_axis = 1-build_axis
			KEY_U:
				build_kind = -1
			KEY_F10:
				toggle_touch_preview()
			KEY_SPACE:
				if not paused and (phase==Phase.DAY or phase==Phase.NIGHT):
					dodge_requested = true
			KEY_ENTER:
				if not paused and phase==Phase.DAY:
					hud.confirm_night()
			KEY_E:
				if not paused:
					upgrade_house()
			KEY_Q:
				if not paused:
					upgrade_bat()
			KEY_F:
				if not paused:
					repair_house()
			KEY_T:
				if not paused:
					place_trap()
			KEY_TAB:
				if not paused and (phase == Phase.DAY or phase == Phase.NIGHT):
					hud.toggle_details()
			KEY_M:
				if not paused and (phase == Phase.DAY or phase == Phase.NIGHT):
					hud.toggle_map()
			KEY_C:
				if not paused and (phase == Phase.DAY or phase == Phase.NIGHT):
					companions.cycle_policy()
			KEY_V:
				if not paused and (phase==Phase.DAY or phase==Phase.NIGHT):
					companions.set_rally(aim_at_screen(get_viewport().get_mouse_position()))
			KEY_G:
				if not paused:
					recruit_ally()
			KEY_J:
				if not paused and (phase == Phase.DAY or phase == Phase.NIGHT):
					armory.cycle(self)
			KEY_B:
				if not paused:
					armory.craft(self)
			KEY_X:
				if not paused:
					armory.craft_ammo(self)
			KEY_R:
				if phase == Phase.DEFEAT or phase == Phase.VICTORY:
					restart()
				elif not paused and (phase == Phase.DAY or phase == Phase.NIGHT):
					armory.start_reload(self)

func _physics_process(delta: float) -> void:
	if phase != Phase.DAY and phase != Phase.NIGHT:
		return
	if paused:
		return
	message_clock = maxf(0,message_clock-delta)
	player_invulnerability = maxf(0.0,player_invulnerability-delta)
	armory.step(delta)
	update_tracers(delta)
	combat_fx.step(delta)
	audio_feedback.ambience(phase==Phase.NIGHT,district.weather,delta)
	if mobile_mode:
		touch_controls.advance(delta)
	move_player(delta)
	update_camera(delta)
	update_aim()
	attack_clock = maxf(0.0,attack_clock-delta)
	tick_melee(delta)
	var holding_attack = touch_controls.wants_fire() if mobile_mode else desktop_attack_held and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	if build_kind>=0:
		holding_attack = false
		attack_buffer = 0.0
	if not holding_attack and (mobile_mode or not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)):
		attack_release_required = false
	if not attack_release_required and (attack_buffer>0.0 or holding_attack) and attack_clock<=0.0 and aim_marker.visible and motion.dodge_time<=0.0:
		attack_buffer = 0.0
		attack()
	attack_buffer = maxf(0.0,attack_buffer-delta)
	collect()
	update_tutorial()
	survival.step(self,delta)
	district.step(delta)
	arena.living.audio_step(audio_feedback,player.position,phase==Phase.NIGHT,district.weather,delta)
	if player_hp<=0.0:
		defeat()
		return
	if phase == Phase.DAY:
		companions.step(delta)
		if FACTIONS_ENABLED: faction_world.step(delta)
		remaining -= delta
		if remaining <= 0:
			begin_night()
	elif phase == Phase.NIGHT:
		tick_wave_spawns(delta)
		if phase==Phase.ERROR: return
		update_enemies(delta)
		update_traps(delta)
		companions.step(delta)
		if player_hp <= 0 or house_hp <= 0:
			defeat()
		elif pending == 0 and enemies.is_empty():
			finish_wave()
	autosave_clock -= delta
	if autosave_clock<=0.0:
		autosave_clock = 30.0
		if phase==Phase.DAY and not save_checkpoint(): notify("No se pudo guardar automáticamente.")
	hud_clock -= delta
	if hud_clock<=0.0:
		hud_clock = 0.10
		hud.refresh(self)

func update_camera(delta: float, snap: bool = false) -> void:
	PlayerView.follow(camera,player.position,camera_zoom,delta,snap)
	arena.set_house_faded(crosses_house(camera.position,player.position))

func movement_direction(input_vector: Vector2) -> Vector3:
	return PlayerView.movement(input_vector)

func aim_at_screen(screen: Vector2) -> Vector3:
	return PlayerView.aim(camera,screen,player.position)

func touch_aim_direction(input_vector: Vector2) -> Vector3:
	return PlayerView.touch_direction(camera,player.position,input_vector)

func update_aim() -> void:
	if melee_clock>0.0:
		player.look_at(player.position+melee_direction)
		aim_marker.position = player.position+melee_direction*2.0+Vector3(0,0.07,0)
		return
	if mobile_mode:
		if touch_controls.aiming().length_squared()>0.01:
			aim_direction = touch_aim_direction(touch_controls.aiming())
		elif touch_controls.movement().length_squared()>0.01 and not touch_controls.holds_aim():
			aim_direction = movement_direction(touch_controls.movement()).normalized()
		player.look_at(player.position+aim_direction)
		aim_marker.position = player.position+aim_direction*2.0+Vector3(0,0.07,0)
		aim_marker.visible = not touch_controls.drawer and not touch_controls.rally_mode and build_kind<0
		return
	var mouse = get_viewport().get_mouse_position()
	var target = aim_at_screen(mouse)
	var direction = PlayerView.horizontal_direction(player.position,target)
	aim_marker.visible = get_viewport().get_visible_rect().has_point(mouse) and not hud.blocks_pointer(mouse)
	if aim_marker.visible:
		if direction!=Vector3.ZERO:
			aim_direction = direction
		aim_marker.position = target if direction!=Vector3.ZERO else player.position+aim_direction*1.5+Vector3(0,0.07,0)
		player.look_at(player.position+aim_direction)

func move_player(delta: float) -> void:
	if mobile_mode:
		move_with_input(touch_controls.movement(),touch_controls.sprint_latched,delta)
		return
	var arrows = preferences.values.move_keys==1
	var x = float(Input.is_physical_key_pressed(KEY_RIGHT if arrows else KEY_D))-float(Input.is_physical_key_pressed(KEY_LEFT if arrows else KEY_A))
	var y = float(Input.is_physical_key_pressed(KEY_UP if arrows else KEY_W))-float(Input.is_physical_key_pressed(KEY_DOWN if arrows else KEY_S))
	move_with_input(Vector2(x,y),Input.is_physical_key_pressed(KEY_SHIFT),delta)

func move_with_input(input_vector: Vector2,run: bool,delta: float) -> void:
	var direction = movement_direction(input_vector)
	if exhausted and stamina>=35.0:
		exhausted = false
	if dodge_requested:
		dodge_requested = false
		try_dodge(direction)
	var dodging = motion.dodge_time>0.0
	sprinting = run and direction.length_squared()>0.01 and not exhausted and stamina>0.0 and not dodging
	if not dodging:
		stamina = Rules.stamina_after(stamina,sprinting,delta)
	if stamina<=0.0:
		exhausted = true
	player.velocity = motion.step(direction*(0.72 if melee_clock>0.0 else 1.0),sprinting,delta)
	player.velocity.y = -2.0
	var previous_position = player.position
	player.move_and_slide()
	player.position.x = clampf(player.position.x,-Arena.LIMIT,Arena.LIMIT)
	player.position.z = clampf(player.position.z,-Arena.LIMIT,Arena.LIMIT)
	var actual = (player.position-previous_position)/maxf(delta,0.0001)
	motion.after_collision(actual)
	var speed = Vector2(actual.x,actual.z).length()
	visual.set_reload(armory.reload_clock)
	visual.animate(speed>0.1,delta,clampf(speed/PlayerMotion.WALK_SPEED,0.35,1.6))
	foot_distance += speed*delta
	if foot_distance>=0.88 and motion.dodge_time<=0.0:
		foot_distance = fmod(foot_distance,0.88)
		audio_feedback.play_effect("step")
		if sprinting: combat_fx.burst(player.position+Vector3(0,0.10,0),Color("#847b64"),3)

func try_dodge(direction: Vector3) -> bool:
	if paused or (phase!=Phase.DAY and phase!=Phase.NIGHT):
		return false
	if not motion.start_dodge(direction if direction.length_squared()>0.01 else -player.global_basis.z,stamina):
		return false
	stamina -= PlayerMotion.DODGE_COST
	cancel_melee()
	attack_buffer = 0.0
	visual.react_dodge()
	audio_feedback.play_effect("dodge")
	return true

func attack() -> void:
	if attack_clock>0 or melee_clock>0.0 or paused or motion.dodge_time>0.0 or (phase!=Phase.DAY and phase!=Phase.NIGHT):
		return
	if build_kind>=0:
		return
	if armory.selected==Armory.CROSSBOW:
		if not armory.take_shot():
			attack_clock = 0.25
			if armory.reload_clock<=0.0:
				notify("Ballesta vacía. R: recargar.")
			return
		attack_clock = armory.interval(bat_level)
		visual.strike(Armory.CROSSBOW,0.0,0.20)
		audio_feedback.play_effect("shot")
		ranged_attack()
		return
	attack_clock = armory.interval(bat_level)
	melee_clock = armory.windup()
	melee_weapon = armory.selected
	melee_direction = CombatGeometry.flat(-player.global_basis.z).normalized()
	visual.strike(melee_weapon,melee_clock,0.30 if melee_weapon==Armory.AXE else 0.22)
	audio_feedback.play_effect("swing")

func cancel_melee() -> void:
	if melee_clock>0.0 and visual!=null: visual.cancel_strike()
	melee_clock = 0.0
	melee_weapon = -1

func tick_melee(delta: float) -> void:
	if melee_clock<=0.0 or paused: return
	if melee_weapon!=armory.selected or motion.dodge_time>0.0 or build_kind>=0:
		cancel_melee()
		return
	melee_clock = maxf(0.0,melee_clock-delta)
	if melee_clock>0.0: return
	var facing = melee_direction
	var axe = melee_weapon==Armory.AXE
	melee_weapon = -1
	var positions: Array[Vector3] = []
	var radii: Array[float] = []
	for enemy in enemies:
		positions.append(enemy.node.position)
		radii.append(0.25 if enemy.kind==3 else 0.12)
	var targets = CombatGeometry.melee_targets(player.position,facing,positions,armory.melee_reach(),0.55 if axe else 0.28,2 if axe else 3,ai_navigation.all_rects(),radii)
	# Preserve the nearest target's full damage even when removing indices in reverse.
	var primary = targets[0] if not targets.is_empty() else -1
	targets.sort()
	targets.reverse()
	for index in targets:
		var direction = CombatGeometry.flat(enemies[index].node.position-player.position).normalized()
		var falloff = 1.0 if index==primary else (0.70 if axe else 0.80)
		damage_enemy(index,armory.damage(bat_level)*(1.0+survival.level("combat")*0.035)*falloff,direction*(1.35 if axe else 1.05),true)
		survival.gain("combat",1)

func ranged_attack() -> void:
	var direction = CombatGeometry.flat(-player.global_basis.z).normalized()
	var positions: Array[Vector3] = []
	var radii: Array[float] = []
	for enemy in enemies:
		positions.append(enemy["node"].position)
		radii.append(0.75 if enemy["kind"]==3 else (0.55 if enemy["kind"]==2 else 0.43))
	var hit = CombatGeometry.first_hit(player.position,direction,positions,radii,13.0)
	var barrier_distance = district.ray_distance(player.position,direction,defenses.ray_distance(player.position,direction,float(hit.distance)))
	if hit.index>=0 and barrier_distance>=float(hit.distance)-0.001:
		damage_enemy(hit.index,armory.damage(bat_level)*(1.0+survival.level("combat")*0.035),direction*0.55,true)
		survival.gain("combat",1)
	if barrier_distance>0.1:
		create_tracer(player.position+Vector3(0,0.9,0),direction,barrier_distance)

func create_tracer(origin: Vector3,direction: Vector3,distance: float) -> void:
	var node = MeshInstance3D.new()
	var shape = BoxMesh.new()
	shape.size = Vector3(0.035,0.035,distance)
	node.mesh = shape
	var material = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color("#ecd7a0")
	node.material_override = material
	add_child(node)
	node.position = origin+direction*distance*0.5
	node.look_at(node.position+direction)
	tracers.append({"node":node,"remaining":0.12})

func update_tracers(delta: float) -> void:
	for i in range(tracers.size()-1,-1,-1):
		var tracer = tracers[i]
		tracer["remaining"] -= delta
		if tracer["remaining"]<=0.0:
			tracer["node"].queue_free()
			tracers.remove_at(i)

func damage_enemy(index: int, amount: float, impulse: Vector3, player_hit: bool = false) -> void:
	if index<0 or index>=enemies.size() or amount<=0.0 or not is_finite(amount):
		return
	var e = enemies[index]
	var node = e["node"] as Node3D
	e["hp"] -= amount
	if player_hit:
		e.memory_clock = EnemyBrain.MEMORY
		e.last_seen = player.position
		e.remembered_actor = -1
	e["visual"].react_hit()
	combat_fx.burst(node.position+Vector3(0,0.95,0),Color("#796150"),7)
	audio_feedback.play_at("hit",node.position)
	if e["hp"] <= 0:
		kills += 1
		if e["kind"] == 3:
			bosses_defeated += 1
			wood += 3
			metal += 3
			notify("¡Coloso derrotado! +3 madera, +3 metal.")
		if kills%2==0:
			add_pickup(node.position,kills%4==0,true)
		e.warning.hide()
		combat_fx.fallen(node,e["visual"])
		enemies.remove_at(index)
		return
	var heavy = int(e["kind"])>=2 and int(e["kind"])<=3
	if not heavy or float(e["windup"])<=0.0:
		e["stagger"] = 0.08 if heavy else 0.20
		e["windup"] = 0.0
		e["pattern"] = Pattern.NONE
		e["barrier_id"] = -1
		e.warning.hide()
		e.visual.cancel_strike()
		e["cooldown"] = maxf(e["cooldown"],0.20 if heavy else 0.35)
	var resistance = 0.0 if heavy and e.windup>0.0 else (0.20 if e.kind==3 else (0.40 if heavy else 1.0))
	var knocked = CombatGeometry.knockback(node.position,impulse*resistance)
	if not Navigation.blocked(node.position,knocked,ai_navigation.all_rects()):
		node.position = knocked
	refresh_enemy_label(e)

func refresh_enemy_label(e: Dictionary) -> void:
	var label = e["label"] as Label3D
	var ratio = clampf(float(e["hp"])/float(e["max_hp"]),0.0,1.0)
	var filled = ceili(ratio*8)
	label.text = (String(e.kind_name)+"\n" if e.kind!=0 else "")+"■".repeat(filled)+"□".repeat(8-filled)
	label.visible = e["kind"] in [3,5,6] or ratio<0.999 or float(e["windup"])>0.0
	if float(e["windup"]) > 0.0:
		label.text += "\n"+Pattern.name_for(e.get("pattern",Pattern.CLAW))
		label.modulate = Color("#ffb245")
	else:
		label.modulate = Color("#dbebc4") if ratio > 0.5 else Color("#ff9c7e")

func inside_house(p: Vector3, margin: float = 0.0) -> bool:
	var v = p-Arena.HOUSE
	return absf(v.x)<3+margin and absf(v.z)<2.5+margin

func crosses_house(a: Vector3,b: Vector3) -> bool:
	return Navigation.segment_hits(a,b,Arena.HOUSE,Vector2(3.18,2.68))

func house_contact(p: Vector3) -> Vector3:
	var local = p-Arena.HOUSE
	if absf(local.x)/3.0 > absf(local.z)/2.5:
		return Arena.HOUSE+Vector3(signf(local.x)*3.5,0,clampf(local.z,-2.5,2.5))
	return Arena.HOUSE+Vector3(clampf(local.x,-3,3),0,signf(local.z)*3.0)

func tick_wave_spawns(delta: float) -> void:
	if phase!=Phase.NIGHT or paused or pending<=0: return
	# A new group waits for the previous group to be eliminated.
	if Director.starts_group(wave_plan,spawn_slot) and not enemies.is_empty(): return
	spawn_clock -= delta
	if spawn_clock>0.0 or enemies.size()>=enemy_limit(): return
	if Director.starts_group(wave_plan,spawn_slot):
		notify("Grupo %d/%d" % [Director.group_index(wave_plan,spawn_slot)+1,Director.group_count(wave_plan)])
	spawn_enemy()
	if phase==Phase.ERROR: return
	pending -= 1
	spawn_clock = Director.interval_after(wave_plan,spawn_slot)

func wave_progress_text() -> String:
	if Director.starts_group(wave_plan,spawn_slot):
		if enemies.is_empty(): return "Siguiente grupo en %d s" % maxi(0,ceili(spawn_clock))
		return "Elimina el grupo actual"
	var group = Director.group_index(wave_plan,maxi(0,spawn_slot-1))+1
	return "Grupo %d/%d · %d restantes" % [group,Director.group_count(wave_plan),pending+enemies.size()]

func enemy_limit() -> int:
	if preferences.values.quality==0: return 16
	return 24 if OS.has_feature("mobile") else Rules.MAX_ALIVE

func spawn_enemy(restored: Dictionary = {}) -> void:
	var node = Node3D.new()
	var t = rng.randf_range(-15,15)
	var edge = 17.0 if wave<=2 else 26.0
	var points = [Vector3(-edge,0,t),Vector3(edge,0,t),Vector3(t,0,-edge),Vector3(t,0,edge)]
	add_child(node)
	var sides: Array = wave_plan.get("sides",[])
	var kinds: Array = wave_plan.get("kinds",[])
	var slot = clampi(spawn_slot,0,maxi(0,sides.size()-1))
	var side = int(sides[slot]) if not sides.is_empty() else rng.randi_range(0,3)
	node.position = Navigation.free_point(points[side],ai_navigation.all_rects())
	if restored.is_empty() and node.position.distance_to(player.position)<5.0:
		for offset in range(1,4):
			var candidate = Navigation.free_point(points[(side+offset)%4],ai_navigation.all_rects())
			if candidate.distance_to(player.position)>=5.0:
				node.position = candidate
				break
	var kind = int(kinds[slot]) if not kinds.is_empty() else Rules.enemy_kind(wave,rng.randf())
	if not restored.is_empty():
		kind = restored.kind
		node.position = Navigation.free_point(restored.p,ai_navigation.all_rects())
		node.rotation.y = restored.yaw
	var model = Visual.new()
	node.add_child(model)
	if not model.configure(kind!=4,kind):
		node.queue_free()
		phase = Phase.ERROR
		touch_controls.update_visibility()
		hud.show_error("No se pudo cargar el zombi.")
		return
	if restored.is_empty(): spawn_slot += 1
	var hp = Rules.enemy_health(wave,difficulty)*Rules.kind_health(kind)
	var label = Label3D.new()
	label.position.y = 2.05
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 26
	label.pixel_size = 0.0045
	label.outline_size = 8
	node.add_child(label)
	if kind == 1:
		model.scale = Vector3(0.86,0.94,0.86)
	elif kind == 2:
		model.scale = Vector3(1.18,1.14,1.18)
		label.position.y = 2.3
	elif kind == 3:
		model.scale = Vector3(1.55,1.50,1.55)
		label.position.y = 3.0
	elif kind==5:
		model.scale = Vector3(0.90,1.05,0.90)
		label.modulate = Color("#e5bc6f")
	elif kind==6:
		model.scale = Vector3(1.12,0.92,1.12)
		label.modulate = Color("#a8df78")
	model.set_variant(1 if kind==4 else 4+kind%4)
	model.set_enemy_kind(kind)
	var kind_name = Rules.kind_name(kind)
	if kind==4:
		var raids: Array = wave_plan.get("raiders",[])
		var faction = int(raids[slot]) if slot<raids.size() else -1
		if faction>=0 and faction<Factions.NAMES.size():
			kind_name = "SAQUEADOR · "+Factions.NAMES[faction]
	var warning = Pattern.make_warning(node)
	var enemy = {"lane":slot%4,"pattern":Pattern.NONE,"sequence":0,"barrier_id":-1,"warning":warning,"memory_clock":0.0,"last_seen":node.position,"remembered_actor":-2,"route_clock":0.0,"node":node,"visual":model,"hp":hp,"max_hp":hp,"cooldown":0.55,"stagger":0.0,"windup":0.0,"attack_player":false,"attack_ally":-1,"kind":kind,"kind_name":kind_name,"label":label}
	if not restored.is_empty():
		for key in ["hp","max_hp","cooldown","stagger","windup","attack_player","attack_ally","memory_clock","last_seen","kind_name"]:
			enemy[key] = restored[key]
		for key in ["pattern","sequence","barrier_id","lane","remembered_actor"]:
			if restored.has(key): enemy[key] = restored[key]
		if enemy.windup>0.0 and enemy.pattern!=Pattern.NONE:
			Pattern.show_warning(warning,enemy.pattern,enemy.kind==3 and enemy.hp<=enemy.max_hp*0.5)
			model.strike(enemy.pattern,enemy.windup,0.25)
	enemies.append(enemy)
	refresh_enemy_label(enemy)

func update_enemies(delta: float) -> void:
	var cells = EnemyBrain.buckets(enemies)
	var screamers: Array[Vector3] = []
	for enemy in enemies:
		if enemy.kind==5: screamers.append(enemy.node.position)
	for i in range(enemies.size()):
		var e = enemies[i]
		var node = e["node"] as Node3D
		var v = e["visual"]
		e["cooldown"] = maxf(0.0,float(e["cooldown"])-delta)
		e["stagger"] = maxf(0.0,float(e["stagger"])-delta)
		if e["stagger"] > 0.0:
			v.animate(false,delta)
			continue
		var p = node.position
		if e["windup"] > 0.0:
			e["windup"] = maxf(0.0,float(e["windup"])-delta)
			v.animate(false,delta)
			if e["windup"] <= 0.0:
				resolve_enemy_attack(e)
				e.warning.hide()
				e.pattern = Pattern.NONE
				e.barrier_id = -1
				refresh_enemy_label(e)
			continue
		var decision = EnemyBrain.choose(self,e,p,delta)
		var actor = int(decision.actor)
		var target: Vector3 = decision.target
		var barrier = defenses.blocking(p,target)
		if barrier>=0 and p.distance_to(defenses.entries[barrier].p)<=Pattern.reach(Pattern.select(e.kind,e.sequence)):
			v.animate(false,delta)
			if e["cooldown"]<=0.0:
				start_enemy_attack(e,-2,defenses.entries[barrier].p,defenses.entries[barrier].id)
			continue
		var d = target-p
		d.y = 0.0
		var pattern = Pattern.select(e.kind,e.sequence)
		var reach = minf(Pattern.reach(pattern)-0.30,2.15) if actor>=-1 else 0.30
		var enraged = e.kind==3 and e.hp<=e.max_hp*0.5
		var frenzy = 1.22 if enraged else 1.0
		if int(e["kind"])!=5:
			for screamer in screamers:
				if screamer.distance_to(p)<5.0:
					frenzy *= 1.18
					break
		if d.length()>reach or actor==-3:
			var sep = EnemyBrain.separation(enemies,cells,i,p)
			var approach = EnemyBrain.approach(self,e,p,target,actor)
			var destination: Vector3 = ai_navigation.steer(p,approach,e,delta)
			var steering = destination-p
			steering.y = 0.0
			var step = (steering.normalized()+sep*0.85).limit_length(1.0)*minf((1.6+minf(wave,10)*0.06)*Rules.kind_speed(e["kind"])*frenzy*delta,steering.length())
			node.position = AINavigation.move_safe(p,step,ai_navigation.all_rects())
			var actual = node.position-p
			if actual.length_squared()>0.000001:
				node.look_at(node.position+actual)
			else:
				e["route_clock"] = 0.0
			v.animate(actual.length_squared()>0.000001,delta,clampf(actual.length()/maxf(0.0001,delta*1.9),0.5,1.7))
		else:
			v.animate(false,delta)
			if e["cooldown"]<=0.0 and decision.visible:
				start_enemy_attack(e,actor,target)

func inside_bench(p: Vector3) -> bool:
	var q = p-Arena.BENCH
	return absf(q.x)<1.15 and absf(q.z)<0.70

func blocks_zombie(p: Vector3) -> bool:
	return inside_house(p,0.22) or inside_bench(p)

func crosses_bench(a: Vector3,b: Vector3) -> bool:
	return Navigation.segment_hits(a,b,Arena.BENCH,Navigation.BENCH_HALF)

func bench_waypoint(p: Vector3,target: Vector3) -> Vector3:
	return Navigation.waypoint(p,target)

func start_enemy_attack(e: Dictionary,actor: int,target: Vector3,barrier_id: int = -1) -> void:
	var node: Node3D = e.node
	var direction = CombatGeometry.flat(target-node.position)
	if direction.length_squared()>0.001: node.look_at(node.position+direction)
	var pattern = Pattern.select(e.kind,e.sequence)
	var enraged = e.kind==3 and e.hp<=e.max_hp*0.5
	e.sequence = (e.sequence+1)%1000000
	e.pattern = pattern
	e.barrier_id = barrier_id
	e.attack_player = actor==-1
	e.attack_ally = actor if actor>=0 else -1
	e.windup = Pattern.windup(e.kind,pattern,enraged)
	e.cooldown = e.windup+Pattern.recovery(e.kind,pattern,enraged)
	Pattern.show_warning(e.warning,pattern,enraged)
	e.visual.strike(pattern,e.windup,0.32 if e.kind==3 else 0.20)
	refresh_enemy_label(e)

func enemy_can_hit(e: Dictionary,target: Vector3) -> bool:
	var node: Node3D = e.node
	return Pattern.contains(node.position,-node.global_basis.z,target,e.get("pattern",Pattern.NONE)) and not Navigation.blocked(node.position,target,ai_navigation.all_rects())

func hurt_player_from(e: Dictionary,amount: float) -> void:
	if player_invulnerability>0.0 or motion.dodge_time>0.0 or not enemy_can_hit(e,player.position): return
	player_hp = maxf(0.0,player_hp-survival.hurt(amount,e.kind!=4))
	if e.kind==6: survival.infection = minf(100.0,survival.infection+7.0)
	cancel_melee()
	player_invulnerability = 0.45
	visual.react_hit()
	audio_feedback.play_effect("hurt")

func resolve_enemy_attack(e: Dictionary) -> void:
	var node: Node3D = e.node
	var pattern = int(e.get("pattern",Pattern.NONE))
	var factor = (0.75+0.25*difficulty)*Rules.kind_damage(e.kind)*Pattern.multiplier(pattern)
	var wide = pattern==Pattern.SLAM or pattern==Pattern.SWEEP
	if wide:
		combat_fx.burst(node.position+Vector3(0,0.12,0),Color("#a39477"),16)
	if wide or e.attack_player:
		hurt_player_from(e,8.0*factor)
	for index in range(companions.members.size()):
		if not wide and index!=e.attack_ally: continue
		var ally = companions.members[index]
		if ally.hp>0.0 and enemy_can_hit(e,ally.node.position):
			companions.hurt(index,8.0*factor)
			audio_feedback.play_at("hurt",ally.node.position)
	if e.get("barrier_id",-1)>=0:
		for index in range(defenses.entries.size()):
			var entry = defenses.entries[index]
			if entry.id==e.barrier_id and not entry.open and Pattern.contains(node.position,-node.global_basis.z,entry.p,pattern):
				defenses.hurt(index,8.0*factor)
				break
	elif (wide or (not e.attack_player and e.attack_ally<0)) and node.position.distance_to(house_contact(node.position))<=0.55:
		house_hp = maxf(0.0,house_hp-5.0*factor)
		combat_fx.burst(house_contact(node.position)+Vector3(0,0.65,0),Color("#a39477"),6)
		audio_feedback.play_at("house",node.position)

func place_trap() -> bool:
	if paused or phase != Phase.DAY:
		return false
	if wood < 3 or metal < 1:
		notify("Trampa: necesitas 3 madera y 1 metal.")
		return false
	if traps.size() >= 8:
		notify("Máximo de 8 trampas activas.")
		return false
	var p = player.position
	if inside_house(p,0.75) or p.distance_to(Arena.BENCH)<1.6 or Navigation.free_point(p,ai_navigation.all_rects()).distance_to(p)>0.05:
		notify("Busca un espacio libre para la trampa.")
		return false
	for trap in traps:
		if trap["node"].position.distance_to(p)<1.5:
			notify("Separa las trampas.")
			return false
	wood -= 3
	metal -= 1
	var node = arena.make_trap(p)
	traps.append({"node":node,"charges":3,"cooldown":0.0})
	notify("Trampa colocada: 3 usos.")
	return true

func update_traps(delta: float = 0.0) -> void:
	for i in range(traps.size()-1,-1,-1):
		var trap = traps[i]
		trap["cooldown"] = maxf(0.0,float(trap["cooldown"])-delta)
		if trap["cooldown"] > 0.0:
			continue
		var node = trap["node"] as Node3D
		for j in range(enemies.size()-1,-1,-1):
			var enemy_node = enemies[j]["node"] as Node3D
			if enemy_node.position.distance_to(node.position) < 0.95:
				damage_enemy(j,Rules.TRAP_DAMAGE,(enemy_node.position-node.position).normalized()*0.8)
				trap["charges"] -= 1
				trap["cooldown"] = 0.55
				if trap["charges"] <= 0:
					node.queue_free()
					traps.remove_at(i)
				break

func add_pickup(pos: Vector3,is_metal: bool,loot: bool = false,supply: String = "") -> void:
	if loot:
		var count = 0
		for item in pickups:
			if item["loot"]:
				count += 1
		if count>=64:
			return
	pos = Navigation.free_point(pos,ai_navigation.all_rects())
	var node = arena.make_pickup(pos,is_metal)
	if supply in Survival.ITEMS:
		var label = node.get_child(node.get_child_count()-1) as Label3D
		label.text = Survival.NAMES[Survival.ITEMS.find(supply)].to_upper()
		label.modulate = Color("#b5e6a2")
	pickups.append({"node":node,"metal":is_metal,"loot":loot,"supply":supply})

func collect() -> void:
	for i in range(pickups.size()-1,-1,-1):
		if pickups[i]["node"].global_position.distance_to(player.position)<=1.15 and not Navigation.blocked(player.position,pickups[i]["node"].global_position,ai_navigation.all_rects()):
			collect_pickup(i)

func collect_pickup(index: int,to_stock: bool = false) -> bool:
	if index<0 or index>=pickups.size():
		return false
	var item = pickups[index]
	if item.get("supply","") in Survival.ITEMS:
		if not survival.add(item.supply,1,to_stock):
			return false
	elif item["metal"]:
		metal += 1
	else:
		wood += 1
	if not to_stock:
		survival.gain("gather",1)
		initial_pickups += 1
	audio_feedback.play_effect("pickup")
	item["node"].queue_free()
	pickups.remove_at(index)
	return true

func place_selected_build(point: Vector3) -> bool:
	if build_kind<0 or paused: return false
	var ok = defenses.build(build_kind,point,build_axis)
	if ok:
		build_kind = -1
		attack_release_required = true
	return ok

func recruit_ally() -> bool:
	if not can_build(): return false
	if wood<5 or metal<3:
		notify("Reclutar: 5 madera y 3 metal.")
		return false
	var role = 1
	for candidate in range(1,4):
		if companions.role_count(candidate)<companions.role_count(role): role = candidate
	if not companions.recruit(-1,role):
		notify("No hay plazas para más compañeros.")
		return false
	wood -= 5
	metal -= 3
	notify("Se unió un "+companions.ROLES[role].to_lower()+".")
	return true

func near_faction() -> int:
	return -1

func can_trade(_index: int) -> bool:
	return false

func near_bench() -> bool:
	return player.position.distance_to(Arena.BENCH)<2.8

func can_build() -> bool:
	if paused or phase != Phase.DAY:
		notify("Las mejoras se realizan durante el día.")
		return false
	if not near_bench():
		notify("Acércate a la mesa de trabajo.")
		return false
	return true

func upgrade_house() -> bool:
	if house_level>=8:
		notify("Casa al máximo nivel.")
		return false
	if not can_build():
		return false
	if wood<Rules.house_cost(house_level) or metal<1:
		notify("Reforzar: %d madera y 1 metal." % Rules.house_cost(house_level))
		return false
	wood -= Rules.house_cost(house_level)
	metal -= 1
	house_level += 1
	house_max += 45
	house_hp = minf(house_max,house_hp+45)
	arena.reinforce(house_level)
	notify("Casa reforzada.")
	return true

func upgrade_bat() -> bool:
	if bat_level>=8:
		notify("Armas al máximo nivel.")
		return false
	if not can_build():
		return false
	if metal<Rules.bat_cost(bat_level):
		notify("Mejorar armas: %d metal." % Rules.bat_cost(bat_level))
		return false
	metal -= Rules.bat_cost(bat_level)
	bat_level += 1
	notify("Armas mejoradas.")
	return true

func repair_house() -> bool:
	if not can_build():
		return false
	if house_hp>=house_max:
		notify("La casa ya está al máximo de vida.")
		return false
	if wood<2:
		notify("Reparar: necesitas 2 madera.")
		return false
	wood -= 2
	house_hp = minf(house_max,house_hp+35)
	notify("Casa reparada.")
	return true

func finish_wave() -> void:
	if phase!=Phase.NIGHT or pending>0 or not enemies.is_empty() or player_hp<=0.0 or house_hp<=0.0:
		return
	best = maxi(best,wave)
	save_record()
	var reward_wood = int(wave_plan.get("wood",2))
	var reward_metal = int(wave_plan.get("metal",1))
	wood += reward_wood
	metal += reward_metal
	player_hp = minf(100,player_hp+20)
	survival.fatigue = maxf(0.0,survival.fatigue-12.0)
	survival.add("food",1,true)
	survival.add("water",1,true)
	if FACTIONS_ENABLED: factions.reward(self)
	companions.dawn()
	if campaign_goal>0 and wave>=campaign_goal:
		victory()
		return
	wave += 1
	begin_day()
	notify("Nivel superado · +%d madera · +%d metal" % [reward_wood,reward_metal])
	if not save_checkpoint():
		notify("No se pudo guardar el nuevo día.")

func victory() -> void:
	if phase!=Phase.NIGHT or pending>0 or not enemies.is_empty(): return
	best = maxi(best,wave)
	save_record()
	Checkpoint.erase(checkpoint_path)
	phase = Phase.VICTORY
	cancel_melee()
	attack_buffer = 0.0
	dodge_requested = false
	aim_marker.hide()
	motion.reset()
	visual.set_frozen(true)
	companions.freeze(true)
	faction_world.freeze(true)
	combat_fx.clear_corpses()
	district.rain.emitting = false
	audio_feedback.set_paused(true)
	arena.living.set_paused(true)
	touch_controls.update_visibility()
	arena.set_night(false)
	hud.show_victory()

func continue_endless() -> void:
	if phase!=Phase.VICTORY: return
	campaign_goal = 0
	wave += 1
	tutorial_stage = 4
	audio_feedback.set_paused(false)
	arena.living.set_paused(false)
	visual.set_frozen(false)
	companions.freeze(false)
	faction_world.freeze(false)
	begin_day()
	save_checkpoint()
	hud.show_game()
	touch_controls.update_visibility()

func update_tutorial() -> void:
	if not tutorial_enabled or wave!=1: return
	if tutorial_stage==0 and initial_pickups>=2: tutorial_stage = 1
	if tutorial_stage==1 and (house_level>0 or bat_level>0 or armory.owned[1] or traps.size()>0 or defenses.entries.size()>0): tutorial_stage = 2
	if phase==Phase.NIGHT and tutorial_stage<3: tutorial_stage = 3
	if tutorial_stage==3 and kills>kills_at_dusk: tutorial_stage = 4

func objective_text() -> String:
	if phase==Phase.NIGHT: return "Protege la casa · %d restantes" % (pending+enemies.size())
	if tutorial_enabled and wave==1:
		match tutorial_stage:
			0: return "Recoge 2 recursos (%d/2)" % mini(2,initial_pickups)
			1: return "Ve a la mesa y prepara una mejora"
			2: return "Prepárate para la primera noche"
	return district.mission_text()

func defeat() -> void:
	if phase!=Phase.DAY and phase!=Phase.NIGHT:
		return
	Checkpoint.erase(checkpoint_path)
	phase = Phase.DEFEAT
	arena.living.set_paused(true)
	district.rain.emitting = false
	cancel_melee()
	for enemy in enemies: enemy.warning.hide()
	audio_feedback.set_paused(true)
	attack_buffer = 0.0
	dodge_requested = false
	aim_marker.hide()
	visual.set_frozen(true)
	companions.freeze(true)
	faction_world.freeze(true)
	for e in enemies:
		e["visual"].set_frozen(true)
	touch_controls.update_visibility()
	hud.show_defeat(wave,kills)

func notify(value: String) -> void:
	message = value
	message_clock = 4

func set_paused(value: bool) -> void:
	if phase!=Phase.DAY and phase!=Phase.NIGHT:
		return
	if paused==value:
		return
	paused = value
	audio_feedback.set_paused(value)
	arena.living.set_paused(value)
	district.rain.emitting = district.weather_particles and not value and district.weather>=2
	desktop_attack_held = false
	if value:
		build_kind = -1
	attack_buffer = 0.0
	dodge_requested = false
	attack_release_required = true
	aim_marker.hide()
	motion.velocity = Vector3.ZERO
	player.velocity = Vector3.ZERO
	visual.set_frozen(value)
	companions.freeze(value)
	faction_world.freeze(value)
	for e in enemies:
		e["visual"].set_frozen(value)
	touch_controls.update_visibility()
	hud.show_pause(value)

func pressure() -> float:
	if wave<=2: return 1.0
	var health_ratio = minf(player_hp/100.0,house_hp/maxf(1.0,house_max))
	return clampf(0.85+health_ratio*0.15,0.85,1.0)

func refresh_forecast() -> void:
	if phase == Phase.DAY:
		wave_plan = Director.make_plan(wave,difficulty,wave_seed,0,[],pressure())
		faction_world.refresh()

func has_checkpoint() -> bool:
	return not Checkpoint.read(checkpoint_path).is_empty()

func save_checkpoint(include_night: bool = false) -> bool:
	if phase != Phase.DAY and not (include_night and phase==Phase.NIGHT):
		return false
	return Checkpoint.write(Checkpoint.capture(self),checkpoint_path)

func save_and_exit() -> void:
	if save_checkpoint(true):
		restart()
	else:
		notify("No se pudo guardar la partida.")
		set_paused(false)

func resume_game() -> bool:
	if phase!=Phase.MENU or not models_ready:
		return false
	var data = Checkpoint.read(checkpoint_path)
	if data.is_empty():
		return false
	for item in data.members:
		if not companions.recruit(-1,item.get("role",clampi(item.get("faction",-1)+1,0,3))):
			phase = Phase.ERROR
			hud.show_error("No se pudo restaurar un compañero.")
			return false
		var member = companions.members.back()
		member["hp"] = float(item.hp)
		member["morale"] = float(item.morale)
		if item.has("personality"):
			for key in ["loyalty","experience","fatigue"]:
				member[key] = float(item.personality[key])
		member["node"].position = Navigation.free_point(item.p)
		companions.refresh_label(member)
	wave = data.wave
	campaign_goal = data.get("campaign_goal",0)
	tutorial_stage = data.get("tutorial_stage",4)
	initial_pickups = data.get("initial_pickups",0)
	difficulty = data.difficulty
	wood = data.wood
	metal = data.metal
	kills = data.kills
	house_level = data.house_level
	bat_level = data.bat_level
	bosses_defeated = data.bosses
	player_hp = data.hp
	house_max = 150.0+45.0*house_level
	house_hp = data.house_hp
	remaining = data.remaining
	stamina = data.stamina
	exhausted = stamina<=0.0
	player.position = Navigation.free_point(data.position)
	update_camera(0.0,true)
	wave_seed = data.seed
	# Legacy faction fields are deliberately ignored in horde mode.
	companions.policy = data.policy
	companions.rally = data.get("rally",Vector3(0,0,2))
	if data.has("survival"):
		survival.restore(data.survival)
	if data.has("defenses"):
		defenses.restore(data.defenses)
	player.position = Navigation.free_point(player.position,ai_navigation.all_rects())
	for member in companions.members:
		member.node.position = Navigation.free_point(member.node.position,ai_navigation.all_rects())
	update_camera(0.0,true)
	if data.has("armory"):
		armory.restore(data.armory)
		visual.set_weapon(armory.selected)
	for level in range(1,mini(house_level,4)+1):
		arena.reinforce(level)
	for trap in data.traps:
		var node = arena.make_trap(Navigation.free_point(trap.p,ai_navigation.all_rects()))
		traps.append({"node":node,"charges":trap.charges,"cooldown":0.0})
	for item in data.pickups:
		add_pickup(item.p,item.metal,item.loot,item.get("supply",""))
	phase = Phase.DAY
	if data.has("district"):
		district.restore(data.district)
	else:
		district.start_day(wave,wave_seed)
	refresh_forecast()
	faction_world.set_day(true)
	arena.set_night(false)
	if data.has("night"):
		var night = data.night
		phase = Phase.NIGHT
		kills_at_dusk = night.get("kills_at_dusk",kills)
		wave_plan = night.plan.duplicate(true)
		for i in range(wave_plan.kinds.size()):
			if wave_plan.kinds[i]==4: wave_plan.kinds[i] = 0
			wave_plan.raiders[i] = -1
		wave_plan.title = String(wave_plan.title).replace(" + incursión","")
		pending = night.pending
		spawn_slot = night.spawn_slot
		spawn_clock = night.spawn_clock
		attack_clock = night.attack_clock
		melee_clock = night.get("melee_clock",0.0)
		melee_weapon = night.get("melee_weapon",-1)
		melee_direction = night.get("melee_direction",Vector3.FORWARD)
		if melee_clock>0.0: visual.strike(melee_weapon,melee_clock,0.22)
		armory.reload_clock = night.reload_clock
		player_invulnerability = night.invulnerability
		for item in night.enemies:
			var migrated = item.duplicate(true)
			if migrated.kind==4:
				migrated.kind = 0
				migrated.kind_name = Rules.kind_name(0)
			spawn_enemy(migrated)
			if phase==Phase.ERROR: return false
		rng.state = night.rng_state
		arena.set_night(true)
		faction_world.set_day(false)
	district.apply_weather(0.0,true)
	attack_release_required = true
	notify("Partida recuperada.")
	hud.show_game()
	touch_controls.update_visibility()
	return true

func restart() -> void:
	get_tree().reload_current_scene()

func load_record() -> int:
	var config = ConfigFile.new()
	if config.load("user://record.cfg")==OK:
		return int(config.get_value("game","best",0))
	return 0

func save_record() -> void:
	var config = ConfigFile.new()
	config.set_value("game","best",best)
	config.save("user://record.cfg")
