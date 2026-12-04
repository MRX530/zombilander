extends Node3D
const Arena = preload("res://scripts/arena.gd")
const Nav = preload("res://scripts/navigation.gd")
const Geometry = preload("res://scripts/combat_geometry.gd")
const AINavigation = preload("res://scripts/ai_navigation.gd")
const Visual = preload("res://scripts/character_visual.gd")
const NAMES = ["Clínica abandonada","Almacén industrial","Mercado vecinal"]
const CENTERS = [Vector3(-33,0,-24),Vector3(33,0,-24),Vector3(0,0,-34)]
const WEATHER = ["Despejado","Niebla","Lluvia","Tormenta"]
const EVENTS = ["Sin evento","Suministros perdidos","Superviviente aislado","Comerciante itinerante"]
var game
var sites: Array[Dictionary] = []
var walls: Array = []
var visited: Array[bool] = [false,false,false]
var looted_day: Array[int] = [0,0,0]
var weather: int = 0
var event: int = 0
var event_done: bool = false
var event_site: int = 0
var event_node: Node3D
var escorting: bool = false
var mission_site: int = 0
var mission_state: int = 0
var completed: int = 0
var current_day: int = 0
var rain: GPUParticles3D
var weather_particles: bool = true
var weather_mix: float = 0.0
var sight_factor: float = 1.0

func setup(controller) -> void:
	game = controller
	for i in range(3):
		build_site(i)
	setup_rain()

func wall(pos: Vector3,size: Vector3,color: Color) -> void:
	game.arena.box(pos,size,color,true)
	walls.append([Vector3(pos.x,0,pos.z),Vector2(size.x*0.5+0.36,size.z*0.5+0.36)])

func prop(pos: Vector3,size: Vector3,color: Color) -> void:
	game.arena.box(pos,size,color,false)

func furniture(pos: Vector3,size: Vector3,color: Color) -> void:
	prop(pos,size,color)
	game.arena.add_obstacle("Furniture",Vector3(pos.x,(pos.y+size.y*0.5)*0.5,pos.z),Vector3(size.x,pos.y+size.y*0.5,size.z))

func build_site(index: int) -> void:
	var pos: Vector3 = CENTERS[index]
	var tint = [Color("#8b9991"),Color("#777d81"),Color("#947e60")][index]
	prop(pos+Vector3(0,0.015,0),Vector3(7.4,0.03,7.4),Color("#61605a"))
	wall(pos+Vector3(0,1.15,-3.3),Vector3(7.0,2.3,0.25),tint)
	for side in [-1.0,1.0]:
		wall(pos+Vector3(side*3.4,1.15,0),Vector3(0.25,2.3,6.7),tint)
		wall(pos+Vector3(side*2.35,1.15,3.3),Vector3(2.1,2.3,0.25),tint)
		prop(pos+Vector3(side*1.28,1.25,3.3),Vector3(0.13,2.5,0.35),Color("#444842"))
	prop(pos+Vector3(0,2.42,3.3),Vector3(2.7,0.22,0.34),Color("#494b43"))
	# Roofless cutaways keep the actual walkable rooms visible.
	for side in [-1.0,1.0]:
		furniture(pos+Vector3(side*2.55,0.60,-1.5),Vector3(1.12,1.20,2.35),Color("#59564d"))
		prop(pos+Vector3(side*2.55,1.11,-1.5),Vector3(1.12,0.14,2.35),Color("#938674"))
		for shelf in range(2):
			prop(pos+Vector3(side*2.55,1.30,-2.0+shelf),Vector3(0.58,0.26,0.50),tint.darkened(0.22))
	if index==0:
		furniture(pos+Vector3(2.2,0.45,1.6),Vector3(1.0,0.9,1.8),Color("#adb5ae"))
		prop(pos+Vector3(2.2,0.97,1.6),Vector3(0.93,0.14,1.7),Color("#d0cfc0"))
	elif index==1:
		for j in range(3):
			prop(pos+Vector3(-2.4,0.35+j*0.6,1.8),Vector3(1.0,0.6,0.9),Color("#896d4a"))
		game.arena.add_obstacle("Stack",pos+Vector3(-2.4,0.95,1.8),Vector3(1.0,1.9,0.9))
	else:
		furniture(pos+Vector3(2.1,0.65,1.5),Vector3(1.0,1.3,2.0),Color("#72604b"))
	var cache = Node3D.new()
	add_child(cache)
	cache.position = pos+Vector3(0,0,-1.65)
	var box = game.arena.box(Vector3.ZERO,Vector3(0.85,0.55,0.65),Color("#b69c65"),false)
	box.reparent(cache,false)
	box.position.y = 0.275
	var label = Label3D.new()
	label.text = "SUMINISTROS"
	label.position.y = 1.0
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 28
	label.pixel_size = 0.006
	cache.add_child(label)
	var sign = Label3D.new()
	sign.text = NAMES[index].to_upper()
	sign.position = pos+Vector3(0,2.9,3.45)
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.font_size = 30
	sign.pixel_size = 0.007
	add_child(sign)
	game.arena.add_obstacle("Cache",cache.position+Vector3(0,0.275,0),Vector3(0.85,0.55,0.65))
	# The interaction point is in front of the solid chest, never inside it.
	sites.append({"cache":cache,"label":label,"p":cache.position+Vector3(0,0,1.05)})

func blocked(a: Vector3,b: Vector3) -> bool:
	for rect in walls:
		if Nav.segment_hits(a,b,rect[0],rect[1]): return true
	return false

func ray_distance(origin: Vector3,direction: Vector3,maximum: float) -> float:
	var distance = maximum
	for rect in game.ai_navigation.world_rects:
		distance = minf(distance,Geometry.rect_entry(origin,direction,rect[0],rect[1],distance))
	return distance

func near_site(p: Vector3) -> int:
	for i in range(sites.size()):
		if p.distance_to(sites[i].p)<2.1 and not Nav.blocked(p,sites[i].p,game.ai_navigation.all_rects()): return i
	return -1

func available(index: int) -> bool:
	return looted_day[index]==0 or current_day-looted_day[index]>=3

func refresh_sites() -> void:
	for i in range(sites.size()):
		sites[i].label.text = "SUMINISTROS" if available(i) else "VACÍO"

func start_day(day: int,seed_value: int) -> void:
	current_day = day
	var rng = RandomNumberGenerator.new()
	rng.seed = seed_value
	weather = 0 if day==1 else rng.randi_range(0,3)
	event = 0 if day==1 else 1+(day-2)%3
	event_site = (day-1)%3
	event_done = false
	escorting = false
	if mission_state!=1:
		mission_site = (day-1)%3
		mission_state = 0
	refresh_sites()
	spawn_event()
	apply_weather(0.0,true)

func event_position() -> Vector3:
	return Nav.free_point(CENTERS[event_site]+Vector3(0,0,6.0),game.ai_navigation.all_rects())

func spawn_event() -> void:
	if is_instance_valid(event_node):
		event_node.queue_free()
	event_node = null
	if event==0 or event_done: return
	event_node = Node3D.new()
	add_child(event_node)
	event_node.position = event_position()
	if event==1:
		var crate = game.arena.box(Vector3.ZERO,Vector3(0.9,0.7,0.9),Color("#ad9a54"),false)
		crate.reparent(event_node,false)
		crate.position.y = 0.35
	else:
		var actor = Visual.new()
		event_node.add_child(actor)
		actor.configure(false)
	var label = Label3D.new()
	label.text = EVENTS[event]
	label.position.y = 2.0
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 30
	label.pixel_size = 0.006
	event_node.add_child(label)

func reward(wood: int,metal: int,supplies: Dictionary) -> void:
	game.wood += wood
	game.metal += metal
	for key in supplies:
		var amount = int(supplies[key])
		if not game.survival.add(key,amount):
			game.survival.add(key,amount,true)

func interact() -> bool:
	if game.paused or game.phase!=1: return false
	if mission_state==1 and game.near_bench():
		reward(4,3,{"food":2,"water":2})
		mission_state = 2
		completed += 1
		game.notify("Encargo entregado. Recompensa recibida.")
		return true
	if is_instance_valid(event_node) and not event_done and game.player.position.distance_to(event_node.position)<2.8:
		if event==2:
			escorting = true
			game.notify("Lleva al superviviente a la mesa de trabajo.")
			return true
		if event==3:
			if game.metal<2:
				game.notify("Comerciante: 2 metal por medicina y agua.")
				return false
			game.metal -= 2
			reward(0,0,{"medicine":1,"water":3})
		else:
			reward(3,2,{"food":2,"cloth":1})
		event_done = true
		spawn_event()
		game.notify("Evento completado.")
		return true
	var index = near_site(game.player.position)
	if index<0:
		game.notify("Acércate a un alijo, evento o mesa para entregar el encargo.")
		return false
	if not available(index) and not (mission_state==0 and mission_site==index):
		game.notify("Alijo vacío. Se repone cada tres días.")
		return false
	if available(index):
		var supplies = [{"medicine":2,"cloth":3},{"fuel":2,"cloth":1},{"food":3,"water":3}][index]
		reward(2 if index==1 else 1,4 if index==1 else 1,supplies)
		looted_day[index] = current_day
		refresh_sites()
		game.survival.gain("gather",5)
	if mission_state==0 and mission_site==index:
		mission_state = 1
		game.notify("Encargo recuperado. Regresa a la mesa.")
	else:
		game.notify("Alijo recuperado: "+NAMES[index])
	return true

func step(delta: float) -> void:
	for i in range(CENTERS.size()):
		if not visited[i] and game.player.position.distance_to(CENTERS[i])<6.0:
			visited[i] = true
			game.notify("Descubrimiento: "+NAMES[i])
	if game.phase==1 and escorting and is_instance_valid(event_node) and not event_done:
		var target: Vector3 = game.player.position
		if event_node.position.distance_to(target)>2.0:
			var waypoint: Vector3 = game.ai_navigation.next_waypoint(event_node.position,target)
			var movement = (waypoint-event_node.position).limit_length(3.8*delta)
			var before = event_node.position
			event_node.position = AINavigation.move_safe(before,movement,game.ai_navigation.all_rects())
			movement = event_node.position-before
			if movement.length_squared()>0.00001:
				event_node.look_at(event_node.position+movement)
			var actor = event_node.get_child(0)
			if actor.has_method("animate"): actor.animate(movement.length_squared()>0.00001,delta)
		if event_node.position.distance_to(Arena.BENCH)<3.4 and game.near_bench():
			reward(3,2,{"medicine":1})
			event_done = true
			escorting = false
			spawn_event()
			game.notify("Superviviente rescatado. Recompensa recibida.")
	if is_instance_valid(event_node):
		event_node.visible = game.phase==1
	apply_weather(delta)

func setup_rain() -> void:
	rain = GPUParticles3D.new()
	rain.amount = 160 if OS.has_feature("mobile") else 420
	rain.lifetime = 0.7
	rain.visibility_aabb = AABB(Vector3(-22,-15,-22),Vector3(44,30,44))
	rain.local_coords = false
	var process = ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = Vector3(15,0.2,15)
	process.direction = Vector3(0,-1,0)
	process.spread = 8
	process.initial_velocity_min = 10
	process.initial_velocity_max = 14
	process.gravity = Vector3(0,-5,0)
	rain.process_material = process
	var mesh = BoxMesh.new()
	mesh.size = Vector3(0.018,0.35,0.018)
	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color("#b9cbd0")
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material = mat
	rain.draw_pass_1 = mesh
	rain.emitting = false
	add_child(rain)

func apply_weather(delta: float,snap: bool = false) -> void:
	var desired = [0.009,0.040,0.022,0.034][weather]
	weather_mix = desired if snap else lerpf(weather_mix,desired,1.0-exp(-2.0*delta))
	game.arena.environment.fog_density = weather_mix
	game.arena.environment.fog_light_color = Color("#65717a") if weather>=1 else Color("#505b5e")
	sight_factor = [1.0,0.72,0.85,0.75][weather]
	var night = game.phase==2
	var dusk = clampf(1.0-game.remaining/22.0,0.0,1.0) if game.phase==1 else 0.0
	var sun = 0.48 if night else lerpf(1.18,0.68,dusk)
	var ambient = 0.35 if night else lerpf(0.65,0.45,dusk)
	game.arena.light.light_energy = sun*[1.0,0.80,0.72,0.56][weather]
	game.arena.light.light_color = Color("#a4b9da") if night else Color("#e9d7bd").lerp(Color("#dfa37c"),dusk)
	game.arena.environment.ambient_light_energy = ambient*[1.0,0.9,0.8,0.7][weather]
	game.arena.porch_light.light_energy = 1.6 if night else dusk*0.8
	game.arena.bench_light.light_energy = 1.15 if night else dusk*0.55
	game.arena.living.step(delta,game.player.position,night,weather,dusk)
	game.arena.terrain.step_wind(delta,weather,game.arena.living.reduced)
	rain.position = game.player.position+Vector3(0,7,0)
	rain.emitting = weather_particles and weather>=2 and not game.paused

func mission_text() -> String:
	if mission_state==2: return "Encargo entregado"
	if mission_state==1: return "Entrega en la mesa de trabajo"
	return "Recupera el alijo: "+NAMES[mission_site]

func snapshot() -> Dictionary:
	return {"day":current_day,"visited":visited.duplicate(),"looted":looted_day.duplicate(),"weather":weather,"event":event,"event_done":event_done,"event_site":event_site,"escorting":escorting,"escort_position":event_node.position if is_instance_valid(event_node) else event_position(),"mission_site":mission_site,"mission_state":mission_state,"completed":completed}

static func valid_snapshot(data) -> bool:
	if not data is Dictionary: return false
	for key in ["day","weather","event","event_site","mission_site","mission_state","completed"]:
		if not data.get(key) is int or data[key]<0: return false
	if data.day<1 or data.day>100000 or data.weather>3 or data.event>3 or data.event_site>2 or data.mission_site>2 or data.mission_state>2 or data.completed>data.day: return false
	for key in ["event_done","escorting"]:
		if not data.get(key) is bool: return false
	if not data.get("visited") is Array or data.visited.size()!=3 or not data.get("looted") is Array or data.looted.size()!=3: return false
	for i in range(3):
		if not data.visited[i] is bool or not data.looted[i] is int or data.looted[i]<0 or data.looted[i]>data.day: return false
	var pos = data.get("escort_position")
	return pos is Vector3 and pos.is_finite() and absf(pos.x)<=Arena.LIMIT and absf(pos.z)<=Arena.LIMIT

func restore(data: Dictionary) -> void:
	current_day = data.day
	visited.assign(data.visited)
	looted_day.assign(data.looted)
	weather = data.weather
	event = data.event
	event_done = data.event_done
	event_site = data.event_site
	escorting = data.escorting
	mission_site = data.mission_site
	mission_state = data.mission_state
	completed = data.completed
	refresh_sites()
	spawn_event()
	if is_instance_valid(event_node):
		event_node.position = data.escort_position
	apply_weather(0.0,true)
