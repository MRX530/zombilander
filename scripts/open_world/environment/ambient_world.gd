extends Node3D
## Bounded audiovisual presentation; never changes AI noise, spawn or gameplay.
const Sfx = preload("res://scripts/sfx.gd")
const Conditions = preload("res://scripts/open_world/environment/ambient_conditions.gd")
const MAX_SPATIAL_EVENTS: int = 3
var audio: Sfx
var rain: MultiMeshInstance3D
var dust: MultiMeshInstance3D
var reduced: bool = false
var weather: int = 0
var clock: float = 0.0
var nature_clock: float = 2.5
var step_distance: float = 0.0
var update_clock: float = 0.0
var seed_value: int = 194
var rng = RandomNumberGenerator.new()
var rain_offsets: Array[Vector3] = []
var dust_offsets: Array[Vector3] = []

func setup(world_seed: int,mobile: bool) -> void:
	seed_value = world_seed
	reduced = mobile
	rng.seed = hash([world_seed,0x7ab4])
	audio = Sfx.new()
	add_child(audio)
	audio.streams["horn"] = audio.make_sound(0.33,370.0,345.0,0.04)
	rain = batch("Rain",Vector3(0.018,0.34,0.018),Color(0.70,0.81,0.87,0.48),48 if mobile else 96)
	dust = batch("WindborneLeaves",Vector3(0.075,0.018,0.045),Color(0.65,0.57,0.39,0.85),10 if mobile else 22)
	for i in range(rain.multimesh.instance_count):
		rain_offsets.append(Vector3(rng.randf_range(-12,12),rng.randf_range(0,8),rng.randf_range(-12,12)))
	for i in range(dust.multimesh.instance_count):
		dust_offsets.append(Vector3(rng.randf_range(-12,12),rng.randf_range(0,1),rng.randf_range(-12,12)))
	rain.hide()
	dust.hide()

func batch(label: String,size: Vector3,tint: Color,count: int) -> MultiMeshInstance3D:
	var shape = BoxMesh.new()
	shape.size = size
	var mat = StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if tint.a<1.0: mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = shape
	mm.instance_count = count
	var node = MultiMeshInstance3D.new()
	node.name = label
	node.multimesh = mm
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node

func set_quality(fraction: float) -> void:
	rain.multimesh.visible_instance_count = ceili(rain.multimesh.instance_count*clampf(fraction,0.0,1.0))
	dust.multimesh.visible_instance_count = ceili(dust.multimesh.instance_count*clampf(fraction,0.0,1.0))

func play_effect(kind: String) -> void:
	audio.play_effect(kind)

func play_world(kind: String,p: Vector2,presenter,volume: float = -21.0) -> void:
	var local: Vector2 = presenter.origin.to_local(p)
	audio.play_at(kind,Vector3(local.x,presenter.field.height_at(p.x,p.y)+0.7,local.y),volume)

func step(delta: float,player: Vector3,world_pos: Vector2,presenter,hour: float,seconds: int,travel: float,running: bool) -> void:
	clock += delta
	weather = Conditions.weather_at(seed_value,seconds)
	var night: bool = hour<6.0 or hour>=19.0
	audio.ambience(night,weather,delta)
	step_distance += maxf(0.0,travel)
	# Walking has shorter steps than a sprint. Audio tracks actual distance,
	# independent of physics frame rate; no AI noise event is generated.
	var step_length: float = 0.78 if running else 0.60
	if step_distance>=step_length:
		step_distance = fmod(step_distance,step_length)
		audio.play_at("step",player,-19.0 if running else -24.0)
	nature_clock -= delta
	if nature_clock<=0.0:
		nature_clock = rng.randf_range(5.0,10.0)
		var angle: float = rng.randf_range(0.0,TAU)
		var p: Vector2 = world_pos+Vector2(cos(angle),sin(angle))*rng.randf_range(7.0,12.0)
		var cell: Vector2i = presenter.world.cell_at(p)
		if presenter.presented.has(cell):
			var region: Dictionary = presenter.regions.describe(p.x,p.y)
			var kind: String = "creak" if weather>=2 or region.structure_suitability>0.50 else ("insects" if night else "birds")
			play_world(kind,p,presenter,-24.0)
	update_clock += delta
	if update_clock<0.05: return
	update_clock = 0.0
	position = player
	var wind_speed: float = Conditions.wind(weather)
	rain.visible = weather>=2
	dust.visible = weather<2
	if rain.visible:
		for i in range(rain.multimesh.visible_instance_count if rain.multimesh.visible_instance_count>=0 else rain_offsets.size()):
			var offset: Vector3 = rain_offsets[i]
			var x: float = fposmod(offset.x+clock*wind_speed+12.0,24.0)-12.0
			var y: float = fposmod(offset.y-clock*13.0,8.0)-0.5
			rain.multimesh.set_instance_transform(i,Transform3D(Basis(Vector3.FORWARD,-0.16*wind_speed),Vector3(x,y,offset.z)))
	if dust.visible:
		for i in range(dust.multimesh.visible_instance_count if dust.multimesh.visible_instance_count>=0 else dust_offsets.size()):
			var offset: Vector3 = dust_offsets[i]
			var x: float = fposmod(offset.x+clock*wind_speed+12.0,24.0)-12.0
			var z: float = fposmod(offset.z+clock*0.22+12.0,24.0)-12.0
			var ground: float = presenter.field.height_at(world_pos.x+x,world_pos.y+z)
			var y: float = ground-player.y+0.12+offset.y*0.25+0.20*absf(sin(clock*2.0+i))
			dust.multimesh.set_instance_transform(i,Transform3D(Basis(Vector3.UP,clock+i),Vector3(x,y,z)))

func play_encounters(world,humans,presenter,focus: Vector2) -> void:
	var used: int = 0
	for id in humans.attacks:
		if used>=MAX_SPATIAL_EVENTS: return
		if not humans.active.has(id): continue
		var p: Vector2 = humans.active[id].position
		if p.distance_squared_to(focus)>576.0: continue
		play_world("swing",p,presenter,-22.0)
		used += 1
	for id in world.simulation.attacks:
		if used>=MAX_SPATIAL_EVENTS: return
		for cell in presenter.presented:
			if not world.active[cell].zombies.has(id): continue
			var p: Vector2 = world.active[cell].zombies[id].position
			if p.distance_squared_to(focus)<=576.0:
				play_world("swing",p,presenter,-25.0)
				used += 1
			break
