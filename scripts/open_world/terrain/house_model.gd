extends RefCounted
## Single authored property: scene transforms are hand-selected, never RNG.
## Existing lot identity, structural bodies, entrance, save data are preserved.
const Decay = preload("res://scripts/open_world/terrain/house_model_decay.gd")
const Finish = preload("res://scripts/open_world/terrain/house_model_finish.gd")
const Yard = preload("res://scripts/open_world/terrain/yard_dressing.gd")
const SITE: String = "building:-1:0:3"
const SCENE: String = "res://scenes/art/casa_modelo.tscn"
static var preview_enabled: bool = true

static func ground(house: Node3D,lot: Dictionary,field,local: Vector3) -> float:
	var rotated: Vector3 = house.basis*Vector3(local.x,0,local.z)
	var p: Vector2 = lot.position+Vector2(rotated.x,rotated.z)
	return Yard.surface_height(field,p)-house.position.y

static func register_solid(house: Node3D,lot: Dictionary,local: Vector3,extent: Vector2) -> void:
	var rotated: Vector3 = house.basis*Vector3(local.x,0,local.z)
	var at: Vector2 = lot.position+Vector2(rotated.x,rotated.z)
	var yaw: float = house.rotation.y
	var expanded := Vector2(absf(cos(yaw))*extent.x+absf(sin(yaw))*extent.y,absf(sin(yaw))*extent.x+absf(cos(yaw))*extent.y)
	var chunk: Node3D = house.get_parent()
	var solids: Array = chunk.get_meta("town_solids",[])
	solids.append(Rect2(at-expanded*0.5,expanded))
	chunk.set_meta("town_solids",solids)

static func replace(house: Node3D,lot: Dictionary,field) -> bool:
	if not preview_enabled or field.world_seed!=194 or lot.id!=SITE or house.dimensions!=Vector3(6,3.6,8): return false
	if house.has_node("CasaModelo"): return true
	if not ResourceLoader.exists(SCENE): return false
	var packed: PackedScene = load(SCENE)
	if packed==null: return false
	var model: Node3D = packed.instantiate()
	# Hide only old visual surfaces. Keep foundation and every original collider.
	for child in house.get_children():
		if not child is Node3D or child is CollisionObject3D: continue
		if child is MeshInstance3D and child.position.y<0.0:
			child.material_override=Finish.material("foundation","plinth","wall_normal",Color("#938a73"),4.0)
			continue
		child.hide()
	house.set_meta("authored_house_model",true)
	house.add_child(model)
	Finish.architecture(model)
	Finish.yard(model)
	for node in model.get_children():
		if node.get_meta("grounded",false): node.position.y=ground(house,lot,field,node.position)+0.015
	for name in ["PostLeft","PostRight"]:
		var post: StaticBody3D = model.get_node(name)
		var bottom: float = ground(house,lot,field,post.position)
		var footing: MeshInstance3D = post.get_node("Footing")
		var span: float = maxf(0.10,-0.65-bottom+0.06)
		footing.position.y=bottom+span*0.5
		footing.scale.y=span
		register_solid(house,lot,post.position,Vector2(0.32,0.32))
	var chair: Node3D = model.get_node("ChairAnchor")
	register_solid(house,lot,chair.position,Vector2(0.48,0.48))
	var tree: Node3D = model.get_node("TreeAnchor")
	register_solid(house,lot,tree.position,Vector2(0.48,0.48))
	# The tree's single mesh participates in the existing camera cutaway.
	var mesh: MeshInstance3D
	for item in tree.get_node("Tree").find_children("*","MeshInstance3D",true,false):
		mesh=item
		break
	if is_instance_valid(mesh):
		Finish.tree_finish(tree,mesh)
		mesh.reparent(house.get_parent(),true)
		mesh.set_meta("art_tree",true)
		mesh.set_meta("house_model_tree",true)
		mesh.set_meta("near_mesh",mesh.mesh)
		mesh.set_meta("far_mesh",mesh.mesh)
	var decay := Decay.new()
	decay.name = "PropertyAbandonment"
	model.add_child(decay)
	decay.build(house,lot,field,ground,register_solid)
	var lens: MeshInstance3D = model.get_node("RearLens")
	var lamp: OmniLight3D = model.get_node("RearLamp")
	lamp.add_to_group("tropical_pilot_lamps")
	lamp.set_meta("lens",lens.mesh.material)
	return true
