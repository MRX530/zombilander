extends Node3D
## Two bounded, shared MultiMeshes for contact shadows and impact debris.
const MAX_CONTACTS: int = 48
const MAX_PARTICLES: int = 48
const Ground = preload("res://scripts/open_world/terrain/yard_dressing.gd")
var contact_count: int = 0
var player_shadow: MultiMeshInstance3D
var contacts: MultiMeshInstance3D
var impacts: MultiMeshInstance3D
var particles: Array[Dictionary] = []
var rng = RandomNumberGenerator.new()
var fraction: float = 1.0

func setup() -> void:
	rng.seed = 0x78ab
	var image = Image.create(64,64,false,Image.FORMAT_RGBA8)
	for y in range(64):
		for x in range(64):
			var r: float = Vector2((x+0.5)/32.0-1.0,(y+0.5)/32.0-1.0).length()
			var core: float = 1.0-smoothstep(0.10,0.40,r)
			var penumbra: float = 1.0-smoothstep(0.18,1.0,r)
			image.set_pixel(x,y,Color(0.035,0.045,0.058,0.48*core+0.27*penumbra))
	image.generate_mipmaps()
	var shadow = StandardMaterial3D.new()
	shadow.albedo_texture = ImageTexture.create_from_image(image)
	shadow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shadow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shadow.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var plane = PlaneMesh.new()
	plane.size = Vector2.ONE
	contacts = make_batch(plane,shadow,MAX_CONTACTS,false)
	# The controlled character must not inherit the slower NPC update cadence.
	player_shadow = make_batch(plane,shadow,1,false)
	var fleck = SphereMesh.new()
	fleck.radius = 0.5
	fleck.height = 1.0
	fleck.radial_segments = 5
	fleck.rings = 2
	var mat = StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.94
	mat.metallic_specular = 0.08
	impacts = make_batch(fleck,mat,MAX_PARTICLES,true)

func make_batch(mesh: Mesh,mat: Material,count: int,colors: bool) -> MultiMeshInstance3D:
	var mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = colors
	mm.mesh = mesh
	mm.instance_count = count
	mm.visible_instance_count = 0
	var node = MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node

func set_quality(value: float) -> void:
	fraction = clampf(value,0.0,1.0)

func shadow_transform(at: Vector3,width: float,terrain) -> Transform3D:
	var world: Vector2 = terrain.origin.to_world(Vector2(at.x,at.z))
	var height: float = Ground.surface_height(terrain.field,world)
	var normal: Vector3 = terrain.field.normal_at(world.x,world.y)
	var right: Vector3 = Vector3.RIGHT.slide(normal).normalized()
	var back: Vector3 = right.cross(normal).normalized()
	var effect_basis = Basis(right,normal,back).scaled(Vector3(width,1.0,width*0.78))
	return Transform3D(effect_basis,Vector3(at.x,height+0.045,at.z))

func update_player_contact(player: Node3D,terrain,enabled: bool = true) -> void:
	player_shadow.multimesh.visible_instance_count = 1 if enabled else 0
	if enabled: player_shadow.multimesh.set_instance_transform(0,shadow_transform(player.position,0.94,terrain))

func refresh_contacts(player: Node3D,zombies: Dictionary,humans: Dictionary,animals: Dictionary,terrain) -> void:
	var candidates: Array[Dictionary] = []
	var groups: Array = [zombies,humans,animals]
	for group_index in range(groups.size()):
		for node in groups[group_index].values():
			if not is_instance_valid(node) or not node.visible: continue
			var distance: float = player.position.distance_squared_to(node.position)
			if distance<=24.0*24.0:
				candidates.append({"at":node.position,"distance":distance,"width":0.58 if group_index==2 else 0.82})
	candidates.sort_custom(func(a,b): return a.distance<b.distance)
	contact_count = mini(candidates.size(),ceili(MAX_CONTACTS*fraction))
	for i in range(contact_count):
		var candidate: Dictionary = candidates[i]
		contacts.multimesh.set_instance_transform(i,shadow_transform(candidate.at,candidate.width,terrain))
	contacts.multimesh.visible_instance_count = contact_count

func burst(at: Vector3,hit: bool,direction: Vector3 = Vector3.ZERO,heavy: bool = false) -> void:
	var count: int = ceili((16.0 if heavy else (11.0 if hit else 5.0))*fraction)
	var forward: Vector3 = Vector3(direction.x,0,direction.z).normalized()
	for i in range(count):
		if particles.size()>=MAX_PARTICLES: particles.pop_front()
		var velocity = Vector3(rng.randf_range(-0.65,0.65),rng.randf_range(0.5,2.0),rng.randf_range(-0.65,0.65))+forward*rng.randf_range(1.1,3.0 if heavy else 2.4)
		var tint: Color = [Color("#713a32"),Color("#8e4b3c"),Color("#a46b51")][i%3] if hit else Color("#c5b694")
		particles.append({"p":at,"v":velocity,"life":rng.randf_range(0.25,0.52),"size":rng.randf_range(0.025,0.060),"color":tint,"hit":hit})

func step(delta: float) -> void:
	if particles.is_empty():
		impacts.multimesh.visible_instance_count = 0
		return
	for i in range(particles.size()-1,-1,-1):
		var item: Dictionary = particles[i]
		item.life -= delta
		if item.life<=0.0:
			particles.remove_at(i)
			continue
		var velocity: Vector3 = item.v
		velocity.y -= 5.0*delta
		item.v = velocity
		item.p += velocity*delta
		# Limit streaks below their emission level; the system is not a physics solver.
		if velocity.y<0.0 and item.life<0.12: item.v *= 0.8
	for i in range(particles.size()):
		var item: Dictionary = particles[i]
		var size: float = float(item.size)*clampf(float(item.life)*8.0,0.1,1.0)
		var stretch: float = 1.8 if item.hit else 1.0
		var effect_basis: Basis = Basis.from_scale(Vector3(size,size,size*stretch))
		var velocity: Vector3 = item.v
		if item.hit and velocity.length_squared()>0.01 and absf(velocity.normalized().dot(Vector3.UP))<0.98:
			effect_basis = Basis.looking_at(velocity.normalized(),Vector3.UP).scaled(Vector3(size,size,size*stretch))
		impacts.multimesh.set_instance_transform(i,Transform3D(effect_basis,item.p))
		impacts.multimesh.set_instance_color(i,item.color)
	impacts.multimesh.visible_instance_count = particles.size()

func recenter(shift: Vector2) -> void:
	for item in particles: item.p -= Vector3(shift.x,0,shift.y)
	contacts.multimesh.visible_instance_count = 0
	player_shadow.multimesh.visible_instance_count = 0

func freeze() -> void:
	particles.clear()
	impacts.multimesh.visible_instance_count = 0
	contacts.multimesh.visible_instance_count = 0
	player_shadow.multimesh.visible_instance_count = 0
