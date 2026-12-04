extends Node3D
## One bounded plume for the active fire, fixed marks for completed fires.
const Building = preload("res://scripts/open_world/terrain/building_visual.gd")
var plumes: Array[MeshInstance3D] = []
var ember: MeshInstance3D
var clock: float = 0.0
var burning: bool = false
var roof_height: float
static var smoke_mesh: SphereMesh
static var ember_mesh: BoxMesh

func setup(descriptor: Dictionary) -> void:
	set_process(false)
	roof_height = float(descriptor.height)
	var front: Vector2 = descriptor.facing
	var footprint: Vector2 = descriptor.footprint
	var side := Vector2(-front.y,front.x)
	var depth := footprint.x*0.5 if absf(front.x)>0.5 else footprint.y*0.5
	for i in range(5):
		var p := front*(depth+0.19)+side*(float(i)-2.0)*0.44
		var band := BoxMesh.new()
		var tall := 1.65+float(posmod(hash([descriptor.id,i]),3))*0.29
		band.size = Vector3(0.035,tall,0.44) if absf(front.x)>0.5 else Vector3(0.44,tall,0.035)
		var tint: Color = [Color("#322d27"),Color("#262622"),Color("#494039")][i%3]
		add_mesh(band,Building.material_for(tint),Vector3(p.x,tall*0.5+0.04,p.y),self)
	var roof_mark := BoxMesh.new()
	roof_mark.size = Vector3(footprint.x*0.43,0.035,footprint.y*0.47)
	add_mesh(roof_mark,Building.material_for(Color("#342d29")),Vector3(0,roof_height+0.035,0),self)

func set_burning(value: bool) -> void:
	if value==burning: return
	burning = value
	set_process(burning)
	if not burning:
		for plume in plumes: plume.queue_free()
		plumes.clear()
		ember.queue_free()
		ember = null
		return
	if smoke_mesh==null:
		smoke_mesh = SphereMesh.new()
		smoke_mesh.radial_segments = 7
		smoke_mesh.rings = 4
		ember_mesh = BoxMesh.new()
		ember_mesh.size = Vector3(0.48,0.21,0.48)
	var flame := StandardMaterial3D.new()
	flame.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flame.albedo_color = Color("#ff9b42")
	ember = add_mesh(ember_mesh,flame,Vector3(0,roof_height+0.25,0),self)
	for i in range(5):
		var haze := StandardMaterial3D.new()
		haze.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		haze.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		haze.albedo_color = Color(0.20,0.19,0.17,0.36)
		plumes.append(add_mesh(smoke_mesh,haze,Vector3.ZERO,self))

func _process(delta: float) -> void:
	if not burning or ember==null or not is_visible_in_tree(): return
	clock += delta
	ember.scale.y = 1.0+0.35*sin(clock*15.0)+0.20*sin(clock*23.0)
	for i in range(plumes.size()):
		var age := fposmod(clock*0.42+float(i)/float(plumes.size()),1.0)
		var plume := plumes[i]
		plume.position = Vector3(age*1.7,roof_height+0.28+age*4.8,age*0.9)
		plume.scale = Vector3.ONE*lerpf(0.55,2.4,age)
		plume.material_override.albedo_color.a = 0.45*(1.0-age)*smoothstep(0.0,0.14,age)

static func add_mesh(mesh: Mesh,material: Material,at: Vector3,parent: Node3D) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.position = at
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node
