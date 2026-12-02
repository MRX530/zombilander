extends Node3D
## Two bounded, shared MultiMeshes for contact shadows and impact debris.
const MAX_CONTACTS: int = 48
const MAX_PARTICLES: int = 32
var contacts: MultiMeshInstance3D
var impacts: MultiMeshInstance3D
var particles: Array[Dictionary] = []
var rng = RandomNumberGenerator.new()
var fraction: float = 1.0

func setup() -> void:
	rng.seed = 0x78ab
	var image = Image.create(32,32,false,Image.FORMAT_RGBA8)
	for y in range(32):
		for x in range(32):
			var r: float = Vector2((x+0.5)/16.0-1.0,(y+0.5)/16.0-1.0).length()
			image.set_pixel(x,y,Color(0.08,0.09,0.08,0.35*(1.0-smoothstep(0.12,1.0,r))))
	image.generate_mipmaps()
	var shadow = StandardMaterial3D.new()
	shadow.albedo_texture = ImageTexture.create_from_image(image)
	shadow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shadow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shadow.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var plane = PlaneMesh.new()
	plane.size = Vector2.ONE
	contacts = make_batch(plane,shadow,MAX_CONTACTS,false)
	var fleck = SphereMesh.new()
	fleck.radius = 0.5
	fleck.height = 1.0
	fleck.radial_segments = 5
	fleck.rings = 2
	var mat = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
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

func shadow_at(at: Vector3,width: float,terrain,index: int) -> void:
	var world: Vector2 = terrain.origin.to_world(Vector2(at.x,at.z))
	var height: float = terrain.field.height_at(world.x,world.y)
	var normal: Vector3 = terrain.field.normal_at(world.x,world.y)
	var right: Vector3 = Vector3.RIGHT.slide(normal).normalized()
	var back: Vector3 = right.cross(normal).normalized()
	var basis = Basis(right,normal,back).scaled(Vector3(width,1.0,width*0.78))
	contacts.multimesh.set_instance_transform(index,Transform3D(basis,Vector3(at.x,height+0.10,at.z)))

func refresh_contacts(player: Node3D,zombies: Dictionary,humans: Dictionary,animals: Dictionary,terrain) -> void:
	var index: int = 0
	shadow_at(player.position,1.05,terrain,index)
	index += 1
	var groups: Array = [zombies,humans,animals]
	for group_index in range(groups.size()):
		for node in groups[group_index].values():
			if index>=MAX_CONTACTS: break
			shadow_at(node.position,0.58 if group_index==2 else 0.82,terrain,index)
			index += 1
	contacts.multimesh.visible_instance_count = index

func burst(at: Vector3,hit: bool) -> void:
	var count: int = ceili((10.0 if hit else 5.0)*fraction)
	for i in range(count):
		if particles.size()>=MAX_PARTICLES: particles.pop_front()
		var velocity = Vector3(rng.randf_range(-1.6,1.6),rng.randf_range(0.4,1.8),rng.randf_range(-1.6,1.6))
		particles.append({"p":at,"v":velocity,"life":rng.randf_range(0.18,0.38),"size":rng.randf_range(0.035,0.075),"color":Color("#b28d66") if hit else Color("#d9d4b9")})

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
	for i in range(particles.size()):
		var item: Dictionary = particles[i]
		var size: float = float(item.size)*clampf(float(item.life)*8.0,0.1,1.0)
		impacts.multimesh.set_instance_transform(i,Transform3D(Basis.from_scale(Vector3.ONE*size),item.p))
		impacts.multimesh.set_instance_color(i,item.color)
	impacts.multimesh.visible_instance_count = particles.size()

func recenter(shift: Vector2) -> void:
	for item in particles: item.p -= Vector3(shift.x,0,shift.y)
	contacts.multimesh.visible_instance_count = 0

func freeze() -> void:
	particles.clear()
	impacts.multimesh.visible_instance_count = 0
