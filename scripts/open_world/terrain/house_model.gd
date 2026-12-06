extends RefCounted
## Single authored property: scene transforms are hand-selected, never RNG.
## Existing lot identity, structural bodies, entrance, save data are preserved.
const Decay = preload("res://scripts/open_world/terrain/house_model_decay.gd")
const Kit = preload("res://scripts/open_world/terrain/house_kit.gd")
const Finish = preload("res://scripts/open_world/terrain/house_model_finish.gd")
const Yard = preload("res://scripts/open_world/terrain/yard_dressing.gd")
const SITE: String = "building:-1:0:3"
const SCENE: String = "res://scenes/art/casa_modelo.tscn"
static var preview_enabled: bool = true
static var packed_model:PackedScene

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

# Contact occlusion comes from actual hand-placed objects in the lot,
# evaluated in metric world UVs on the existing pavement material.
static func contact_stamp(house:Node3D,lot:Dictionary,local:Vector3,extent:Vector2) -> Vector4:
	var offset:Vector3=house.basis*Vector3(local.x,0,local.z)
	var world:Vector2=lot.position+Vector2(offset.x,offset.z)
	return Vector4(world.x,world.y,extent.x,extent.y)

static func apply_court_contacts(mat:ShaderMaterial,house:Node3D,lot:Dictionary) -> void:
	var model:Node3D=house.get_node("CasaModelo")
	var table:Node3D=model.get_node("PackingTable")
	var chair:Node3D=model.get_node("ChairAnchor")
	if table.has_meta("packing_table_bounds"):
		var bounds:AABB=table.get_meta("packing_table_bounds")
		mat.set_shader_parameter("contact_table",contact_stamp(house,lot,table.position+bounds.get_center(),Vector2(bounds.size.x*.70,bounds.size.z*.67)))
	if chair.has_meta("fallen_chair_bounds"):
		var bounds:AABB=chair.get_meta("fallen_chair_bounds")
		mat.set_shader_parameter("contact_chair",contact_stamp(house,lot,chair.position+bounds.get_center(),Vector2(bounds.size.x*.72,bounds.size.z*.72)))
	mat.set_shader_parameter("contact_bin",contact_stamp(house,lot,model.get_node("ServiceBin").position,Vector2(.28,.28)))
	mat.set_shader_parameter("contact_bucket",contact_stamp(house,lot,model.get_node("WashBucket").position,Vector2(.24,.24)))
	mat.set_shader_parameter("contact_sheet",contact_stamp(house,lot,Vector3(-4.43,0,-1.65),Vector2(.30,.45)))
	for record in house.get_parent().get_meta("residential_yards",[]):
		if record.site==SITE and record.kind=="wash":
			var p:Vector2=record.rect.get_center()
			mat.set_shader_parameter("contact_wash",Vector4(p.x,p.y,record.rect.size.x*.62,record.rect.size.y*.62))

static func replace(house:Node3D,lot:Dictionary,field)->bool:
	var state:Dictionary=begin_replace(house,lot,field)
	if state.is_empty():return false
	while not replace_step(house,lot,field,state):pass
	return true

static func begin_replace(house:Node3D,lot:Dictionary,field)->Dictionary:
	if not preview_enabled or field.world_seed!=194 or lot.id!=SITE or house.dimensions!=Vector3(6,3.6,8): return {}
	if house.has_node("CasaModelo"): return {"done":true,"model":house.get_node("CasaModelo")}
	if not ResourceLoader.exists(SCENE): return {}
	if packed_model==null: packed_model=load(SCENE)
	if packed_model==null: return {}
	var model: Node3D = packed_model.instantiate()
	if not Kit.install(model,lot):
		model.free()
		push_error("FAIL: approved house kit assembly")
		return {}
	# Hide only old visual surfaces. Keep foundation and every original collider.
	for child in house.get_children():
		if not child is Node3D or child is CollisionObject3D: continue
		if child is MeshInstance3D and child.position.y<0.0:
			child.material_override=Finish.material("foundation","plinth","wall_normal",Color("#938a73"),4.0)
			continue
		child.hide()
	house.set_meta("authored_house_model",true)
	house.add_child(model)
	return {"model":model,"phase":0}

static func replace_step(house:Node3D,lot:Dictionary,field,state:Dictionary)->bool:
	if state.get("done",false):return true
	var model:Node3D=state.model
	var phase:int=state.phase
	match phase:
		0: Finish.architecture(model)
		1: Finish.yard(model)
		2: ground_and_collide(house,lot,field,model)
		3:
			var decay:=Decay.new()
			decay.name="PropertyAbandonment"
			model.add_child(decay)
			decay.begin_build(house,lot,field,ground,register_solid)
			state["decay"]=decay
		4:
			if not state.decay.build_step():return false
		5: add_lamps(model)
	state["phase"]=phase+1
	state["done"]=phase>=5
	return state.done

static func ground_and_collide(house:Node3D,lot:Dictionary,field,model:Node3D)->void:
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
	var table:Node3D=model.get_node("PackingTable")
	if table.has_meta("packing_table_bounds"):
		var bounds:AABB=table.get_meta("packing_table_bounds")
		var body:=StaticBody3D.new();body.name="PackingTableBody";table.add_child(body)
		var shape:=BoxShape3D.new();shape.size=bounds.size
		var collision:=CollisionShape3D.new();collision.shape=shape;collision.position=bounds.get_center();body.add_child(collision)
		var local:Vector3=table.position+bounds.get_center()
		register_solid(house,lot,local,Vector2(bounds.size.x,bounds.size.z))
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

static func add_lamps(model:Node3D)->void:
	var lens: MeshInstance3D = model.get_node("RearLens")
	var lamp: OmniLight3D = model.get_node("RearLamp")
	lamp.add_to_group("tropical_pilot_lamps")
	lamp.set_meta("lens",lens.mesh.material)
	# One shadowless domestic bulb mounted below the existing gallery eave.
	# It uses the same clock and lamp group as the rear wall, not a new system.
	var mount:=MeshInstance3D.new();mount.name="GalleryLampHousing"
	var housing:=BoxMesh.new();housing.size=Vector3(.15,.16,.22)
	var metal:=StandardMaterial3D.new();metal.albedo_color=Color("#55574d");metal.roughness=.94
	housing.material=metal;mount.mesh=housing;mount.position=Vector3(-4.23,1.86,-1.65);model.add_child(mount)
	var glass:=MeshInstance3D.new();glass.name="GalleryLampLens"
	var bulb:=BoxMesh.new();bulb.size=Vector3(.12,.055,.18)
	var bulb_mat:=StandardMaterial3D.new();bulb_mat.albedo_color=Color("#c0ad8b");bulb_mat.emission_enabled=true;bulb_mat.emission=Color("#dfb27f");bulb_mat.emission_energy_multiplier=0.0
	bulb.material=bulb_mat;glass.mesh=bulb;glass.position=Vector3(-4.32,1.78,-1.65);model.add_child(glass)
	var porch:=SpotLight3D.new();porch.name="GalleryNightLamp";porch.position=Vector3(-4.38,1.75,-1.65);porch.light_color=Color("#e0bc8d");porch.spot_range=3.8;porch.spot_angle=55.0;porch.spot_attenuation=.65;porch.spot_angle_attenuation=.8;porch.shadow_enabled=false;porch.visible=false;model.add_child(porch)
	porch.look_at(model.to_global(Vector3(-5.38,.24,-.25)),Vector3.UP)
	porch.add_to_group("tropical_pilot_lamps");porch.set_meta("lens",bulb_mat);porch.set_meta("lamp_energy",2.45)
	return
