extends RefCounted
## Native glTF models, shared PackedScenes and material resources. Fit the
## full imported hierarchy inside the original furniture collision envelope.
const Realistic = preload("res://scripts/open_world/terrain/realistic_assets.gd")
const Detailed = preload("res://scripts/open_world/survival/furniture_detail.gd")
const ROOT = "res://assets/models/furniture_cc0/"
const NAMES: Array[String] = ["bedSingle","bookcaseOpen","bookcaseClosedDoors","kitchenFridge","kitchenCabinet","kitchenSink","kitchenStove","loungeSofa","tableCoffee","table","chair","desk","chairDesk","cardboardBoxClosed","cardboardBoxOpen","cabinetBedDrawer","bathroomCabinet","rugRectangle","books","computerScreen"]
static var scenes: Dictionary = {}
static var materials: Dictionary = {}

static func scene(key: String) -> PackedScene:
	if scenes.has(key): return scenes[key] as PackedScene
	var path: String = ROOT+key+".glb"
	if not ResourceLoader.exists(path): return null
	var packed = load(path) as PackedScene
	if packed!=null: scenes[key] = packed
	return packed

static func complete() -> bool:
	for key in NAMES:
		if scene(key)==null: return false
	return true

static func fit(parent: Node3D,key: String,size: Vector3,yaw: float = 0.0,tint: Color = Color.WHITE) -> Node3D:
	var external: String = {"table":"wooden_table_02","chair":"painted_wooden_chair_02"}.get(key,"")
	if not external.is_empty():
		var authored: Node3D = Realistic.fit(parent,external,size,yaw,true)
		if authored!=null: return authored
	var detailed: Node3D = Detailed.fit(parent,key,size,yaw)
	if detailed!=null: return detailed
	var packed: PackedScene = scene(key)
	if packed==null: return null
	var pivot = Node3D.new()
	parent.add_child(pivot)
	var source = packed.instantiate() as Node3D
	pivot.add_child(source)
	source.rotation.y += yaw
	var pieces: Array[Node] = source.find_children("*","MeshInstance3D",true,false)
	if source is MeshInstance3D: pieces.push_front(source)
	var bounds = AABB()
	var found: bool = false
	for node in pieces:
		var part = node as MeshInstance3D
		if part.mesh==null: continue
		var box: AABB = pivot.global_transform.affine_inverse()*part.global_transform*part.get_aabb()
		bounds = bounds.merge(box) if found else box
		found = true
		for i in range(part.mesh.get_surface_count()):
			var original = part.get_active_material(i)
			if not original is StandardMaterial3D: continue
			var material_key: Array = [original,tint]
			if not materials.has(material_key):
				var mat = original.duplicate() as StandardMaterial3D
				mat.albedo_color *= Color(0.83,0.84,0.79)*tint
				mat.roughness = 0.94
				mat.metallic_specular = 0.12
				materials[material_key] = mat
			part.set_surface_override_material(i,materials[material_key])
	if not found or minf(bounds.size.x,minf(bounds.size.y,bounds.size.z))<0.0001:
		pivot.free()
		return null
	var factor: Vector3 = size/bounds.size
	pivot.scale = factor
	# Pivot is centered on the parent; keep the base of the model grounded.
	pivot.position = -bounds.get_center()*factor
	return pivot
