extends Node3D

const Rules = preload("res://scripts/rules.gd")
const Arena = preload("res://scripts/arena.gd")
const Visual = preload("res://scripts/character_visual.gd")
const HUD = preload("res://scripts/hud.gd")
enum Phase { MENU, DAY, NIGHT, DEFEAT, ERROR }

var arena: Node3D
var player: CharacterBody3D
var visual: Node3D
var camera: Camera3D
var hud: CanvasLayer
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
var spawn_clock: float = 0
var attack_clock: float = 0
var enemies: Array[Dictionary] = []
var pickups: Array[Dictionary] = []
var best: int = 0
var rng = RandomNumberGenerator.new()
var message: String = ""
var message_clock: float = 0.0
var models_ready: bool = false

func _ready() -> void:
	rng.randomize()
	best = load_record()
	arena = Arena.new()
	add_child(arena)
	arena.build()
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
	camera.position = player.position + Vector3(12,18,12)
	camera.look_at(player.position + Vector3(0,0.5,0))
	hud = HUD.new()
	add_child(hud)
	hud.setup(self)
	if not models_ready:
		phase = Phase.ERROR
		hud.show_error("Faltan los modelos GLB. Ejecuta tools/fetch_assets.py o usa el build de GitHub Actions.")
	else:
		hud.show_menu(best)

func start_game(level: int) -> void:
	if phase != Phase.MENU or not models_ready:
		return
	difficulty = clampi(level,0,2)
	begin_day()
	hud.show_game()

func begin_day() -> void:
	phase = Phase.DAY
	remaining = 35
	pending = 0
	arena.set_night(false)
	for item in pickups:
		item["node"].queue_free()
	pickups.clear()
	for i in range(12):
		var p = Vector3(rng.randf_range(-15,15),0,rng.randf_range(-15,15))
		while inside_house(p,1.15) or p.distance_to(Arena.BENCH)<2:
			p = Vector3(rng.randf_range(-15,15),0,rng.randf_range(-15,15))
		add_pickup(p, i%3==0)
	notify("Recoge recursos. Prepara la casa.")

func begin_night() -> void:
	if phase != Phase.DAY:
		return
	phase = Phase.NIGHT
	pending = Rules.wave_count(wave,difficulty)
	spawn_clock = 0
	arena.set_night(true)
	notify("¡La horda se acerca!")

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_ESCAPE:
				if phase == Phase.DAY or phase == Phase.NIGHT:
					set_paused(not paused)
			KEY_ENTER:
				if not paused:
					begin_night()
			KEY_E:
				if not paused:
					upgrade_house()
			KEY_Q:
				if not paused:
					upgrade_bat()
			KEY_F:
				if not paused:
					repair_house()
			KEY_R:
				if phase == Phase.DEFEAT:
					restart()

func _physics_process(delta: float) -> void:
	if phase != Phase.DAY and phase != Phase.NIGHT:
		return
	if paused:
		return
	message_clock = maxf(0,message_clock-delta)
	move_player(delta)
	collect()
	if phase == Phase.DAY:
		remaining -= delta
		if remaining <= 0:
			begin_night()
	elif phase == Phase.NIGHT:
		spawn_clock -= delta
		if pending > 0 and enemies.size() < Rules.MAX_ALIVE and spawn_clock <= 0:
			spawn_enemy()
			pending -= 1
			spawn_clock = Rules.spawn_interval(wave)
		update_enemies(delta)
		if player_hp <= 0 or house_hp <= 0:
			defeat()
		elif pending == 0 and enemies.is_empty():
			finish_wave()
	hud.refresh(self)

func _process(delta: float) -> void:
	if camera == null or player == null or paused:
		return
	camera.position = camera.position.lerp(player.position+Vector3(12,18,12),1-exp(-6*delta))
	camera.look_at(player.position+Vector3(0,0.5,0))

func move_player(delta: float) -> void:
	var x = float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A))
	var y = float(Input.is_physical_key_pressed(KEY_W))-float(Input.is_physical_key_pressed(KEY_S))
	var right = camera.global_basis.x
	right.y = 0
	var forward = -camera.global_basis.z
	forward.y = 0
	var direction = (right.normalized()*x+forward.normalized()*y).limit_length(1)
	player.velocity = direction * 4.7
	player.velocity.y = -2
	player.move_and_slide()
	player.position.x = clampf(player.position.x,-Arena.LIMIT,Arena.LIMIT)
	player.position.z = clampf(player.position.z,-Arena.LIMIT,Arena.LIMIT)
	var mouse = get_viewport().get_mouse_position()
	var hit = Plane(Vector3.UP,0).intersects_ray(camera.project_ray_origin(mouse),camera.project_ray_normal(mouse))
	if hit is Vector3:
		var target = hit as Vector3
		target.y = player.position.y
		if player.position.distance_squared_to(target)>0.02:
			player.look_at(target)
	visual.animate(direction.length()>0.05,delta)
	attack_clock = maxf(0,attack_clock-delta)
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and attack_clock<=0:
		attack()

func attack() -> void:
	if attack_clock>0 or paused or (phase!=Phase.DAY and phase!=Phase.NIGHT):
		return
	attack_clock = 0.65
	visual.strike()
	var facing = -player.global_basis.z
	for i in range(enemies.size()-1,-1,-1):
		var e = enemies[i]
		var node = e["node"] as Node3D
		var d = node.position-player.position
		d.y = 0
		if d.length()>2.25 or facing.dot(d.normalized())<0.28 or crosses_house(player.position,node.position):
			continue
		e["hp"] -= Rules.bat_damage(bat_level)
		if e["hp"] <= 0:
			kills += 1
			if kills%2==0:
				add_pickup(node.position,kills%4==0)
			node.queue_free()
			enemies.remove_at(i)

func inside_house(p: Vector3, margin: float = 0.0) -> bool:
	var v = p-Arena.HOUSE
	return absf(v.x)<3+margin and absf(v.z)<2.5+margin

func crosses_house(a: Vector3,b: Vector3) -> bool:
	for i in range(1,17):
		if inside_house(a.lerp(b,i/16.0),0.18):
			return true
	return false

func house_contact(p: Vector3) -> Vector3:
	var local = p-Arena.HOUSE
	if absf(local.x)/3.0 > absf(local.z)/2.5:
		return Arena.HOUSE+Vector3(signf(local.x)*3.5,0,clampf(local.z,-2.5,2.5))
	return Arena.HOUSE+Vector3(clampf(local.x,-3,3),0,signf(local.z)*3.0)

func spawn_enemy() -> void:
	var node = Node3D.new()
	var t = rng.randf_range(-15,15)
	var points = [Vector3(-17,0,t),Vector3(17,0,t),Vector3(t,0,-17),Vector3(t,0,17)]
	add_child(node)
	node.position = points[rng.randi_range(0,3)]
	var model = Visual.new()
	node.add_child(model)
	if not model.configure(true):
		node.queue_free()
		phase = Phase.ERROR
		hud.show_error("No se pudo cargar el zombi.")
		return
	enemies.append({"node":node,"visual":model,"hp":Rules.enemy_health(wave,difficulty),"cooldown":0.0})

func update_enemies(delta: float) -> void:
	for i in range(enemies.size()):
		var e = enemies[i]
		var node = e["node"] as Node3D
		var v = e["visual"] as Node3D
		var p = node.position
		var target_player = p.distance_to(player.position)<6 and not crosses_house(p,player.position)
		var target = player.position if target_player else house_contact(p)
		var d = target-p
		d.y = 0
		var reach = 1.12 if target_player else 0.24
		e["cooldown"] -= delta
		if d.length()>reach:
			var sep = Vector3.ZERO
			for j in range(enemies.size()):
				if j==i:
					continue
				var other = enemies[j]["node"] as Node3D
				var diff = p-other.position
				var dist = diff.length()
				if dist>0.01 and dist<0.7:
					sep += diff.normalized()*(0.7-dist)
			var step = (d.normalized()+sep*0.7).limit_length(1)*minf((1.6+minf(wave,10)*0.06)*delta,d.length()-reach)
			var next = p+step
			if not inside_house(next,0.22):
				node.position = next
			elif not inside_house(Vector3(next.x,0,p.z),0.22):
				node.position.x = next.x
			elif not inside_house(Vector3(p.x,0,next.z),0.22):
				node.position.z = next.z
			if d.length_squared()>0.001:
				node.look_at(node.position+d)
			v.animate(true,delta)
		else:
			v.animate(false,delta)
			if e["cooldown"]<=0:
				e["cooldown"] = 1.15
				v.strike()
				var factor = 0.75+0.25*difficulty
				if target_player:
					player_hp = maxf(0,player_hp-8*factor)
				else:
					house_hp = maxf(0,house_hp-5*factor)

func add_pickup(pos: Vector3,is_metal: bool) -> void:
	var node = arena.box(Vector3(pos.x,0.22,pos.z),Vector3(0.42,0.36,0.42),Color("#a5afb3") if is_metal else Color("#a77b47"),false)
	pickups.append({"node":node,"metal":is_metal})

func collect() -> void:
	for i in range(pickups.size()-1,-1,-1):
		var item = pickups[i]
		var node = item["node"] as Node3D
		if node.global_position.distance_to(player.position)>1.15:
			continue
		if item["metal"]:
			metal += 1
		else:
			wood += 1
		node.queue_free()
		pickups.remove_at(i)

func near_bench() -> bool:
	return player.position.distance_to(Arena.BENCH)<2.8

func upgrade_house() -> bool:
	if phase!=Phase.DAY or not near_bench() or wood<Rules.house_cost(house_level) or metal<1:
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
	if phase!=Phase.DAY or not near_bench() or metal<Rules.bat_cost(bat_level):
		return false
	metal -= Rules.bat_cost(bat_level)
	bat_level += 1
	notify("Bate mejorado.")
	return true

func repair_house() -> bool:
	if phase!=Phase.DAY or not near_bench() or wood<2 or house_hp>=house_max:
		return false
	wood -= 2
	house_hp = minf(house_max,house_hp+35)
	notify("Casa reparada.")
	return true

func finish_wave() -> void:
	best = maxi(best,wave)
	save_record()
	wood += 2
	metal += 1
	player_hp = minf(100,player_hp+20)
	wave += 1
	begin_day()

func defeat() -> void:
	phase = Phase.DEFEAT
	visual.set_frozen(true)
	for e in enemies:
		e["visual"].set_frozen(true)
	hud.show_defeat(wave,kills)

func notify(value: String) -> void:
	message = value
	message_clock = 4

func set_paused(value: bool) -> void:
	paused = value
	visual.set_frozen(value)
	for e in enemies:
		e["visual"].set_frozen(value)
	hud.show_pause(value)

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
