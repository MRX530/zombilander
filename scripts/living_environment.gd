extends Node3D
# Presentation only: no extra enemies, damage, supplies, or faction logic.
const FIRE = Vector3(6.8,0,4.4)
var arena
var clock: float = 0.0
var dusk: float = 0.0
var night_mix: float = 0.0
var reduced: bool = false
var fire_light: OmniLight3D
var fire_root: Node3D
var flame_outer: MeshInstance3D
var flame_core: MeshInstance3D
var smoke: CPUParticles3D
var birds: Array[Dictionary] = []
var motes: Array[MeshInstance3D] = []
var lamp_lights: Array[OmniLight3D] = []
var sound_clock: float = 3.0
var crackle_clock: float = 1.0
var sound_index: int = 0
var mobile: bool = OS.has_feature("mobile")
var litter: Array[MeshInstance3D] = []
var puddles: Array[MeshInstance3D] = []
var puddle_sizes: Array[Vector3] = []
var wetness: float = 0.0
var litter_clock: float = 0.0

func mat(color: Color,glow: bool = false) -> StandardMaterial3D:
	var value = StandardMaterial3D.new()
	value.albedo_color = color
	value.roughness = 0.95
	if glow:
		value.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		value.emission_enabled = true
		value.emission = color
		value.emission_energy_multiplier = 0.65
	return value

func mesh(parent: Node3D,shape: Mesh,pos: Vector3,material: Material) -> MeshInstance3D:
	var node = MeshInstance3D.new()
	node.mesh = shape
	node.material_override = material
	node.position = pos
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node

func box(parent: Node3D,pos: Vector3,size: Vector3,material: Material) -> MeshInstance3D:
	var shape = BoxMesh.new()
	shape.size = size
	return mesh(parent,shape,pos,material)

func ellipsoid(parent: Node3D,pos: Vector3,size: Vector3,material: Material) -> MeshInstance3D:
	var shape = SphereMesh.new()
	shape.radius = 0.5
	shape.height = 1.0
	shape.radial_segments = 8
	shape.rings = 4
	var node = mesh(parent,shape,pos,material)
	node.scale = size
	return node

func setup(world) -> void:
	arena = world
	fire_root = Node3D.new()
	add_child(fire_root)
	fire_root.position = FIRE
	var stone = mat(Color("#69685a"))
	for i in range(10):
		var angle = TAU*float(i)/10.0
		ellipsoid(fire_root,Vector3(cos(angle)*0.46,0.12,sin(angle)*0.46),Vector3(0.28,0.24,0.24),stone)
	var wood = mat(Color("#514133"))
	for i in range(4):
		var log = box(fire_root,Vector3(0,0.13+float(i)*0.025,0),Vector3(0.72,0.12,0.12),wood)
		log.rotation.y = float(i)*PI/4.0
	arena.add_obstacle("Campfire",FIRE+Vector3(0,0.13,0),Vector3(1.20,0.26,1.20))
	flame_outer = ellipsoid(fire_root,Vector3(0,0.34,0),Vector3(0.40,0.58,0.40),mat(Color("#e78235"),true))
	flame_core = ellipsoid(fire_root,Vector3(0,0.29,0),Vector3(0.21,0.36,0.22),mat(Color("#ffd58a"),true))
	fire_light = OmniLight3D.new()
	fire_root.add_child(fire_light)
	fire_light.position = Vector3(0,0.62,0)
	fire_light.light_color = Color("#ffb46c")
	fire_light.omni_range = 6.0
	fire_light.shadow_enabled = false
	fire_light.light_energy = 0.35
	smoke = CPUParticles3D.new()
	smoke.amount = 12 if mobile else 24
	smoke.lifetime = 2.5
	smoke.preprocess = 1.0
	smoke.direction = Vector3(0.24,1,0.12).normalized()
	smoke.spread = 18.0
	smoke.gravity = Vector3(0.08,0.05,0.02)
	smoke.initial_velocity_min = 0.65
	smoke.initial_velocity_max = 1.2
	smoke.scale_amount_min = 0.45
	smoke.scale_amount_max = 1.1
	var smoke_shape = SphereMesh.new()
	smoke_shape.radius = 0.17
	smoke_shape.height = 0.34
	smoke_shape.radial_segments = 6
	smoke_shape.rings = 3
	var smoke_mat = mat(Color(0.53,0.55,0.52,0.23))
	smoke_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smoke_mat.vertex_color_use_as_albedo = true
	smoke_shape.material = smoke_mat
	smoke.mesh = smoke_shape
	var fade = Gradient.new()
	fade.colors = PackedColorArray([Color(1,1,1,0.35),Color(1,1,1,0.0)])
	smoke.color_ramp = fade
	fire_root.add_child(smoke)
	smoke.position = Vector3(0,0.55,0)
	# Shared wing mesh, small flock with independent phase offsets.
	var wing = ArrayMesh.new()
	var surface = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for vertex in [Vector3.ZERO,Vector3(0.35,0,0.09),Vector3(0.19,0,0.20),Vector3.ZERO,Vector3(0.19,0,0.20),Vector3(0.04,0,0.12)]:
		surface.add_vertex(vertex)
	surface.generate_normals()
	wing = surface.commit()
	var bird_mat = mat(Color("#373b34"))
	bird_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	for i in range(4 if mobile else 6):
		var bird = Node3D.new()
		add_child(bird)
		ellipsoid(bird,Vector3.ZERO,Vector3(0.12,0.10,0.30),bird_mat)
		var left = mesh(bird,wing,Vector3.ZERO,bird_mat)
		left.scale.x = -1.0
		var right = mesh(bird,wing,Vector3.ZERO,bird_mat)
		birds.append({"node":bird,"left":left,"right":right})
	var mote_shape = SphereMesh.new()
	mote_shape.radius = 0.035
	mote_shape.height = 0.07
	mote_shape.radial_segments = 5
	mote_shape.rings = 2
	var mote_mat = mat(Color("#d4d898"),true)
	for i in range(6 if mobile else 12):
		var mote = mesh(self,mote_shape,Vector3.ZERO,mote_mat)
		mote.hide()
		motes.append(mote)
	# Lamps already have physical poles; their lights are distance-culled.
	for pos in [Vector3(-28,3.35,-17.33),Vector3(28,3.35,-17.33),Vector3(5,3.35,-27.33)]:
		var lamp = OmniLight3D.new()
		add_child(lamp)
		lamp.position = pos
		lamp.omni_range = 5.5
		lamp.light_color = Color("#e3c791")
		lamp.shadow_enabled = false
		lamp.light_energy = 0.0
		lamp_lights.append(lamp)
	setup_road_details()
	step(0.0,Vector3(0,0,4),false,0,0.0)

func setup_road_details() -> void:
	# Two shared meshes and a small fixed budget. No physics or gameplay state.
	var paper = QuadMesh.new()
	paper.size = Vector2(0.29,0.19)
	var paper_mat = mat(Color("#b5ad91"))
	paper_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var leaf_mat = mat(Color("#756346"))
	leaf_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	for i in range(10 if mobile else 20):
		var scrap = mesh(self,paper,Vector3.ZERO,paper_mat if i%3==0 else leaf_mat)
		scrap.name = "WindDebris_%d" % i
		scrap.hide()
		litter.append(scrap)
	var pool_shape = CylinderMesh.new()
	pool_shape.top_radius = 0.5
	pool_shape.bottom_radius = 0.5
	pool_shape.height = 0.012
	pool_shape.radial_segments = 10
	var pool_mat = mat(Color("#414d4c"))
	pool_mat.roughness = 0.18
	pool_mat.metallic = 0.12
	var positions: Array[Vector3] = [
		Vector3(-8,0.044,5.3),Vector3(9,0.044,6.6),
		Vector3(-0.7,0.044,10.4),Vector3(0.6,0.044,14.0),
		Vector3(-13.3,0.044,6.4),Vector3(0.5,0.044,22.5)]
	for i in range(4 if mobile else positions.size()):
		var pool = mesh(self,pool_shape,positions[i],pool_mat)
		pool.name = "RainPuddle_%d" % i
		pool.rotation.y = float(i)*0.83
		puddle_sizes.append(Vector3(1.2+float(i%3)*0.22,1.0,0.52+float(i%2)*0.25))
		pool.hide()
		puddles.append(pool)

func step_road_details(delta: float,player: Vector3,weather: int) -> void:
	var wind_speed = [0.65,0.40,1.0,1.8][clampi(weather,0,3)]
	if not reduced:
		litter_clock += delta*float(wind_speed)
	for i in range(litter.size()):
		var scrap = litter[i]
		# Stay within the existing clear roads, including the fence openings.
		var t = fposmod(litter_clock*0.045+float(i)*0.173,1.0)
		var lane = sin(litter_clock*1.7+float(i)*2.4)*0.43
		var lift = 0.10+0.12*pow(maxf(0.0,sin(litter_clock*3.0+float(i))),3.0)
		var pos = Vector3(lerpf(-15.0,15.0,t),lift,6.0+lane)
		if i%2==1:
			pos = Vector3(lane,lift,lerpf(8.0,25.0,t))
		scrap.position = pos
		scrap.rotation = Vector3(-PI*0.5+sin(litter_clock*4.0+float(i))*0.35,litter_clock*0.8+float(i),0)
		var fade = clampf(minf(t,1.0-t)*12.0,0.0,1.0)
		scrap.scale = Vector3.ONE*fade
		scrap.visible = not reduced and fade>0.05 and pos.distance_to(player)<18.0
	var target = 1.0 if weather>=2 else 0.0
	wetness = lerpf(wetness,target,1.0-exp(-delta*0.8)) if delta>0.0 else target
	for i in range(puddles.size()):
		var pool = puddles[i]
		var size = puddle_sizes[i]
		pool.scale = Vector3(size.x*maxf(0.02,wetness),1.0,size.z*maxf(0.02,wetness))
		pool.visible = wetness>0.05 and pool.position.distance_to(player)<24.0

func set_reduced(value: bool) -> void:
	reduced = value
	if value:
		smoke.emitting = false
		for bird in birds: bird.node.hide()
		for mote in motes: mote.hide()
		for scrap in litter: scrap.hide()

func set_paused(value: bool) -> void:
	smoke.speed_scale = 0.0 if value else 1.0

func step(delta: float,player: Vector3,night: bool,weather: int,dusk_value: float) -> void:
	clock += delta
	step_road_details(delta,player,weather)
	dusk = clampf(dusk_value,0.0,1.0)
	var target = 1.0 if night else dusk*0.65
	night_mix = lerpf(night_mix,target,1.0-exp(-2.0*delta)) if delta>0.0 else target
	var storm = weather>=2
	var pulse = 0.88+0.12*sin(clock*9.0)+0.05*sin(clock*21.0)
	flame_outer.scale = Vector3(0.40,0.58*pulse,0.40)
	flame_outer.rotation.z = sin(clock*5.1)*0.15
	flame_core.scale.y = 0.36*(1.0+0.12*sin(clock*13.0))
	fire_light.light_energy = (0.28+1.25*night_mix)*pulse*(0.55 if storm else 1.0)
	smoke.emitting = not reduced and player.distance_to(FIRE)<24.0
	var flock = not reduced and not night and weather<2 and dusk<0.8
	for i in range(birds.size()):
		var bird = birds[i]
		bird.node.visible = flock
		if not flock: continue
		var angle = clock*0.23+float(i)*0.13
		var radius = 12.0+float(i%3)*0.75
		bird.node.position = Vector3(cos(angle)*radius,5.2+float(i%2)*0.35+sin(clock*1.1+float(i))*0.16,sin(angle)*radius)
		var tangent = Vector3(-sin(angle),0,cos(angle))
		bird.node.look_at(bird.node.position+tangent)
		var flap = sin(clock*12.5+float(i)*0.85)*0.65
		bird.left.rotation.z = -flap
		bird.right.rotation.z = flap
	for i in range(motes.size()):
		var mote = motes[i]
		mote.visible = not reduced and night_mix>0.5 and not storm and player.distance_to(FIRE)<18.0
		if mote.visible:
			var angle = clock*(0.28+0.025*float(i))+float(i)*2.4
			mote.position = FIRE+Vector3(cos(angle)*(2.0+float(i%3)),0.6+sin(clock*0.7+float(i))*0.35,sin(angle)*(2.0+float(i%3)))
			mote.scale = Vector3.ONE*(0.6+0.4*sin(clock*1.8+float(i)*0.9))
	for lamp in lamp_lights:
		lamp.light_energy = night_mix*0.85 if player.distance_to(lamp.position)<13.0 else 0.0

func audio_step(audio,player: Vector3,night: bool,weather: int,delta: float) -> void:
	sound_clock -= delta
	crackle_clock -= delta
	if sound_clock<=0.0:
		sound_clock = 6.0+float(sound_index%4)*1.7
		sound_index += 1
		var pos = player+Vector3(cos(float(sound_index)*2.4)*9.0,2.0,sin(float(sound_index)*2.4)*9.0)
		if weather<2:
			audio.play_at("insects" if night else "birds",pos,-23.0)
		else:
			audio.play_at("creak",pos,-24.0)
	if crackle_clock<=0.0:
		crackle_clock = 2.0+float(sound_index%3)*0.6
		if player.distance_to(FIRE)<9.0:
			audio.play_at("fire",FIRE,-25.0)
