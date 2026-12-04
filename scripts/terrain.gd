extends Node3D
const GROUND_SHADER = preload("res://shaders/terrain.gdshader")
const WIND_SHADER = preload("res://shaders/vegetation_wind.gdshader")
var wind_materials: Array[ShaderMaterial] = []
var wind_clock: float = 0.0
var wind_strength: float = 0.45
# Retain the generated positions for headless validation (dummy rendering cannot read MultiMesh transforms reliably).
var grass_positions: PackedVector3Array = PackedVector3Array()

func wind_material(canopy: bool = false) -> ShaderMaterial:
	var mat = ShaderMaterial.new()
	mat.shader = WIND_SHADER
	mat.set_shader_parameter("canopy",canopy)
	wind_materials.append(mat)
	return mat

func step_wind(delta: float,weather: int,reduced: bool) -> void:
	wind_clock += delta
	var strength = 0.0 if reduced else [0.45,0.25,0.8,1.35][clampi(weather,0,3)]
	wind_strength = lerpf(wind_strength,strength,1.0-exp(-3.0*delta))
	for mat in wind_materials:
		mat.set_shader_parameter("wind_clock",wind_clock)
		mat.set_shader_parameter("wind_strength",wind_strength)

static func material(dark: Color, light: Color, scale_value: float = 1.0) -> ShaderMaterial:
	var mat = ShaderMaterial.new()
	mat.shader = GROUND_SHADER
	mat.set_shader_parameter("dark_tint",dark)
	mat.set_shader_parameter("light_tint",light)
	mat.set_shader_parameter("detail_scale",scale_value)
	return mat

func scatter_allowed(p: Vector3, house: Vector3, bench: Vector3, camps: Array, solids: Array = []) -> bool:
	# Keep foliage and small rocks clear of vehicle hulls, fences and props.
	for rect in solids:
		var center: Vector3 = rect[0]
		var half: Vector2 = rect[1]
		if absf(p.x-center.x)<half.x+0.20 and absf(p.z-center.z)<half.y+0.20:
			return false
	if absf(p.x-house.x)<4.4 and absf(p.z-house.z)<3.9:
		return false
	if p.distance_to(bench)<2.3 or absf(p.z-6.0)<1.5 or (absf(p.x)<1.7 and p.z>-2.0):
		return false
	for site in [Vector3(-33,0,-24),Vector3(33,0,-24),Vector3(0,0,-34)]:
		if absf(p.x-site.x)<4.2 and absf(p.z-site.z)<4.2: return false
	if absf(absf(p.x)-33.0)<1.6 and p.z>-24.2 and p.z<6.2: return false
	if absf(p.x)<1.6 and p.z>-34.2 and p.z<-7.8: return false
	for camp in camps:
		if p.distance_to(camp)<4.8:
			return false
	return true

func mesh_material() -> StandardMaterial3D:
	var mat = StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.95
	return mat

func batch(mesh: Mesh, transforms: Array[Transform3D], colors: Array[Color], shadows: bool = false) -> void:
	if transforms.is_empty():
		return
	var multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = mesh
	multimesh.instance_count = transforms.size()
	for i in range(transforms.size()):
		multimesh.set_instance_transform(i,transforms[i])
		multimesh.set_instance_color(i,colors[i])
	var node = MultiMeshInstance3D.new()
	node.multimesh = multimesh
	if not shadows:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)

func grass_mesh() -> ArrayMesh:
	var surface = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(5):
		var angle = TAU*float(i)/5.0
		var side = Vector3(cos(angle),0,sin(angle))
		var lean = Vector3(-sin(angle),0,cos(angle))
		var base = lean*0.08
		surface.add_vertex(base-side*0.045)
		surface.add_vertex(base+side*0.045)
		surface.add_vertex(base+Vector3(0,0.45+float(i%3)*0.065,0)+lean*0.14)
	surface.generate_normals()
	surface.set_material(wind_material())
	return surface.commit()

func populate(house: Vector3,bench: Vector3,camps: Array,solids: Array = []) -> void:
	var rng = RandomNumberGenerator.new()
	rng.seed = 517341
	var grass_transforms: Array[Transform3D] = []
	var grass_colors: Array[Color] = []
	var rock_transforms: Array[Transform3D] = []
	var rock_colors: Array[Color] = []
	for i in range(850 if OS.has_feature("mobile") else 2200):
		var p = Vector3(rng.randf_range(-40,40),0.025,rng.randf_range(-40,40))
		if not scatter_allowed(p,house,bench,camps,solids):
			continue
		var angle = rng.randf()*TAU
		var scale_value = rng.randf_range(0.55,1.15)
		grass_transforms.append(Transform3D(Basis(Vector3.UP,angle).scaled(Vector3.ONE*scale_value),p))
		grass_colors.append(Color("#45543a").lerp(Color("#899363"),rng.randf()*0.65))
		if i%15==0:
			var rock_scale = rng.randf_range(0.11,0.29)
			rock_transforms.append(Transform3D(Basis(Vector3.UP,angle).scaled(Vector3(rock_scale,rock_scale*0.55,rock_scale*0.80)),p+Vector3(0,rock_scale*0.2,0)))
			rock_colors.append(Color("#77786c").lerp(Color("#3a403d"),rng.randf()))
	# Uneven patches near the refuge break up the uniform flat ground.
	for center in [Vector3(-7,0,0),Vector3(7,0,-6),Vector3(-11,0,4),Vector3(11,0,4),Vector3(-4,0,11),Vector3(4,0,13)]:
		for i in range(28 if OS.has_feature("mobile") else 64):
			var pos = center+Vector3(rng.randf_range(-1.7,1.7),0.025,rng.randf_range(-1.8,1.8))
			if not scatter_allowed(pos,house,bench,camps,solids): continue
			var scale_value = rng.randf_range(0.7,1.45)
			grass_transforms.append(Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3.ONE*scale_value),pos))
			grass_colors.append(Color("#506042").lerp(Color("#9ca46a"),rng.randf()))
	grass_positions.clear()
	for transform in grass_transforms:
		grass_positions.append(transform.origin)
	batch(grass_mesh(),grass_transforms,grass_colors)
	var stone = SphereMesh.new()
	stone.radial_segments = 7
	stone.rings = 3
	stone.material = mesh_material()
	batch(stone,rock_transforms,rock_colors)
	var trunks: Array[Transform3D] = []
	var trunk_colors: Array[Color] = []
	var leaves: Array[Transform3D] = []
	var leaf_colors: Array[Color] = []
	for i in range(48):
		var along = -39.0+float(i%12)*7.0+rng.randf_range(-0.7,0.7)
		var edge = 40.9+rng.randf_range(0,0.8)
		var p = [Vector3(along,0,-edge),Vector3(along,0,edge),Vector3(-edge,0,along),Vector3(edge,0,along)][i/12]
		var height = rng.randf_range(3.4,5.8)
		var width = rng.randf_range(0.75,1.20)
		trunks.append(Transform3D(Basis.IDENTITY.scaled(Vector3(width,height,width)),p+Vector3(0,height*0.5,0)))
		trunk_colors.append(Color("#514533").lerp(Color("#77634a"),rng.randf()))
		for j in range(3):
			var offset = Vector3(rng.randf_range(-0.7,0.7),height-0.2+float(j)*0.55,rng.randf_range(-0.7,0.7))
			var crown = rng.randf_range(1.65,2.65)
			leaves.append(Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3(crown,crown*0.83,crown)),p+offset))
			leaf_colors.append(Color("#354536").lerp(Color("#63704b"),rng.randf()))
	var trunk = CylinderMesh.new()
	trunk.top_radius = 0.095
	trunk.bottom_radius = 0.17
	trunk.height = 1.0
	trunk.radial_segments = 7
	trunk.material = mesh_material()
	var foliage = SphereMesh.new()
	foliage.radial_segments = 9
	foliage.rings = 5
	foliage.material = wind_material(true)
	batch(trunk,trunks,trunk_colors,true)
	batch(foliage,leaves,leaf_colors,true)
