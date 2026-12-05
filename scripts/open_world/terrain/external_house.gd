extends RefCounted
## Imported closed shell: chunk owns all nodes; existing exterior physics and
## instanced interiors own interactions. Never download anything at runtime.
const ASSET="res://assets/models/external_trial/boarded-up-house.glb"
const Finish=preload("res://scripts/open_world/terrain/external_house_finish.gd")
const Catalog=preload("res://scripts/open_world/generation/external_building_catalog.gd")
const Trim=preload("res://scripts/open_world/terrain/foundation_trim.gd")
static var scenes:Dictionary={}
static func attach(parent:Node3D,lot:Dictionary)->bool:
	var id:String=lot.external_asset
	var path:String=ASSET if id=="vinish_boarded_house" else Catalog.asset_path(id)
	if path.is_empty():return false
	if not scenes.has(id):
		if not ResourceLoader.exists(path):
			parent.set_meta("external_asset_missing",true)
			return false
		scenes[id]=load(path) as PackedScene
	var packed:PackedScene=scenes[id]
	if packed==null:return false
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
	var expected:Vector3=Vector3(10.06153,6.467843,11.8566) if id=="vinish_boarded_house" else Catalog.ITEMS[id].size
	if count==0 or (bounds.size-expected).abs().length()>0.035:
		anchor.free()
		return false
	model.position=-Vector3(bounds.get_center().x,bounds.position.y,bounds.get_center().z)
	anchor.scale=Vector3.ONE*float(lot.external_scale)
	anchor.rotation.y=atan2(lot.facing.x,lot.facing.y)
	# Validate and center against the original source before modifying only
	# the low concrete component. No position, scale, or collider changes.
	var trimmed:Dictionary=Trim.apply(model,id)
	parent.set_meta("foundation_trim",trimmed)
	if id=="vinish_boarded_house" or bool(Catalog.ITEMS.get(id,{}).get("weather",false)):Finish.weather(model)
	parent.set_meta("external_asset",lot.external_asset)
	parent.set_meta("external_scale",lot.external_scale)
	return true
