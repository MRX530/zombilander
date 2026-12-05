extends RefCounted
## Imported closed shell: chunk owns all nodes; existing exterior physics and
## instanced interiors own interactions. Never download anything at runtime.
const ASSET="res://assets/models/external_trial/boarded-up-house.glb"
const Finish=preload("res://scripts/open_world/terrain/external_house_finish.gd")
static var packed:PackedScene
static func attach(parent:Node3D,lot:Dictionary)->bool:
	if packed==null:
		if not ResourceLoader.exists(ASSET):
			parent.set_meta("external_asset_missing",true)
			return false
		packed=load(ASSET) as PackedScene
	if packed==null: return false
	var anchor:=Node3D.new()
	anchor.name="ExternalHouse"
	parent.add_child(anchor)
	var model:=packed.instantiate() as Node3D
	if model==null:
		anchor.free()
		return false
	anchor.add_child(model)
	var bounds:=AABB()
	var count:int=0
	for child in model.find_children("*","MeshInstance3D",true,false):
		var mesh:MeshInstance3D=child
		if mesh.mesh==null:continue
		var box:AABB=anchor.global_transform.affine_inverse()*mesh.global_transform*mesh.get_aabb()
		bounds=box if count==0 else bounds.merge(box)
		count+=1
	if count==0 or not bounds.size.is_equal_approx(Vector3(10.06153,6.467843,11.8566)):
		anchor.free()
		return false
	model.position=-Vector3(bounds.get_center().x,bounds.position.y,bounds.get_center().z)
	anchor.scale=Vector3.ONE*float(lot.external_scale)
	anchor.rotation.y=atan2(lot.facing.x,lot.facing.y)
	Finish.weather(model)
	parent.set_meta("external_asset",lot.external_asset)
	parent.set_meta("external_scale",lot.external_scale)
	return true
