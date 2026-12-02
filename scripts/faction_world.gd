extends Node3D
const Arena = preload("res://scripts/arena.gd")
const Visual = preload("res://scripts/character_visual.gd")
const Factions = preload("res://scripts/factions.gd")
const Navigation = preload("res://scripts/navigation.gd")
const AINavigation = preload("res://scripts/ai_navigation.gd")
const COLORS = [Color("#a6c18b"),Color("#d2ad72"),Color("#83b8d0")]
var actors: Array[Dictionary] = []
var game
var clock: float = 0.0
var camp_lights: Array[OmniLight3D] = []

func setup(controller) -> void:
	game = controller
	for i in range(Arena.OUTPOSTS.size()):
		var base: Vector3 = Arena.OUTPOSTS[i]
		var color: Color = COLORS[i]
		make_camp(base,color)
		var body = Node3D.new()
		add_child(body)
		body.position = base
		var visual = Visual.new()
		body.add_child(visual)
		if not visual.configure(false):
			body.queue_free()
			continue
		visual.set_variant(i+1)
		if visual.bat != null:
			visual.bat.hide()
		var label = Label3D.new()
		label.position.y = 2.15
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.font_size = 34
		label.pixel_size = 0.006
		label.modulate = color.lightened(0.25)
		body.add_child(label)
		actors.append({"node":body,"visual":visual,"label":label,"base":base,"index":i})
	refresh()

func make_camp(base: Vector3,color: Color) -> void:
	# Tents, supplies, pennant and a fire ring form visible faction outposts.
	game.arena.box(base+Vector3(0,0.02,0),Vector3(7.0,0.04,6.0),Color("#67604c"),false)
	for x in [-2.0,2.0]:
		var p = base+Vector3(x,0,-2.1)
		var left = game.arena.box(p+Vector3(-0.67,1.0,0),Vector3(1.8,0.10,2.4),color.darkened(0.30),false)
		left.rotation.z = deg_to_rad(52)
		var right = game.arena.box(p+Vector3(0.67,1.0,0),Vector3(1.8,0.10,2.4),color.darkened(0.30),false)
		right.rotation.z = deg_to_rad(-52)
		game.arena.box(p+Vector3(0,0.16,0),Vector3(2.5,0.22,2.5),Color("#6e5940"),false)
	for j in range(3):
		game.arena.box(base+Vector3(-2.5,0.28+j*0.42,1.7),Vector3(0.75,0.43,0.68),Color("#866a45").darkened(j*0.06),false)
	game.arena.box(base+Vector3(2.8,1.45,1.2),Vector3(0.12,2.9,0.12),Color("#4d4030"),false)
	game.arena.box(base+Vector3(3.2,2.55,1.2),Vector3(0.8,0.46,0.05),color,false)
	for j in range(8):
		var angle = TAU*j/8.0
		game.arena.box(base+Vector3(1.2+cos(angle)*0.65,0.12,1.7+sin(angle)*0.65),Vector3(0.33,0.24,0.28),Color("#78756a"),false)
	var ember = game.arena.box(base+Vector3(1.2,0.07,1.7),Vector3(0.64,0.12,0.64),Color("#a76537"),false)
	var material = ember.material_override as StandardMaterial3D
	material.emission_enabled = true
	material.emission = Color("#b54d20")
	material.emission_energy_multiplier = 0.55
	var camp_light = OmniLight3D.new()
	add_child(camp_light)
	camp_light.position = base+Vector3(1.2,0.7,1.7)
	camp_light.light_color = Color("#ff9e5d")
	camp_light.omni_range = 6.0
	camp_light.light_energy = 0.2
	camp_lights.append(camp_light)

func refresh() -> void:
	for actor in actors:
		var index = int(actor["index"])
		var state = game.factions.groups[index]
		actor["label"].text = "%s · %s\n%s · %d personas" % [Factions.NAMES[index],game.factions.relation(index),state.action,state.population]

func set_day(day: bool) -> void:
	for camp_light in camp_lights:
		camp_light.light_energy = 0.2 if day else 1.3
	for actor in actors:
		actor["node"].visible = day
		actor["visual"].set_frozen(not day)

func freeze(value: bool) -> void:
	for actor in actors:
		actor["visual"].set_frozen(value or game.phase!=1)

func step(delta: float) -> void:
	clock += delta
	for actor in actors:
		var body = actor["node"] as Node3D
		var origin: Vector3 = actor["base"]
		var action = String(game.factions.groups[actor["index"]].action)
		var angle = clock*0.45+float(actor["index"])*2.0
		var target = origin
		match action:
			"Recolectar", "Explorar":
				target = origin+Vector3(cos(angle)*3.5,0,1.0+sin(angle)*1.4)
			"Construir":
				target = origin+Vector3(-2.6,0,1.2)
			"Protegerse", "Incursión":
				target = origin+Vector3(cos(angle)*2.8,0,2.2)
			_:
				target = origin+Vector3(0,0,0.6)
		var direction = target-body.position
		var moving = direction.length()>0.20
		if moving:
			target = Navigation.free_point(target,game.ai_navigation.all_rects())
			var waypoint: Vector3 = game.ai_navigation.steer(body.position,target,actor,delta)
			var previous = body.position
			body.position = AINavigation.move_safe(previous,(waypoint-previous).limit_length(2.0*delta),game.ai_navigation.all_rects())
			moving = body.position.distance_squared_to(previous)>0.000001
			if moving: body.look_at(body.position+(body.position-previous))
		actor["visual"].animate(moving,delta)
