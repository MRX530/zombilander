extends SceneTree
const World=preload("res://scripts/open_world/chunk_world.gd")
const Presenter=preload("res://scripts/open_world/terrain/chunk_presenter.gd")
const HouseModel=preload("res://scripts/open_world/terrain/house_model.gd")
const Nav=preload("res://scripts/open_world/navigation/local_routes.gd")
const Tropical = preload("res://scripts/open_world/terrain/tropical_pilot.gd")
const SITE="building:-1:0:3"
var checks:int=0
var failures:int=0
func _initialize(): call_deferred("run")
func check(ok:bool,label:String):
	checks+=1
	if not ok: failures+=1; push_error("FAIL: "+label)
func house(p):
	for child in p.presented[Vector2i(-1,0)].get_children():
		if child.get_meta("building_id","")==SITE:return child
	return null
func signature(h):
	var result:Array=[]
	for c in h.collision.get_children(): result.append([c.position,c.shape.size])
	return result
func run():
	# R15 isolation: the tile variant has its own combined contract.
	load("res://scripts/open_world/terrain/house_tile_variant.gd").enabled=false
	var w=World.new(194,2,64,World.Profile.TOWN_ID)
	var p=Presenter.new();root.add_child(p);p.setup(w)
	HouseModel.preview_enabled=false
	p.sync_at(Vector2(16,16),25)
	var old=house(p);var original:Array=signature(old);var old_rects:Array=p.presented[Vector2i(-1,0)].get_meta("town_solids",[]).duplicate();var ids:Dictionary={}
	for chunk in p.presented.values():
		for child in chunk.get_children():
			if child.has_meta("building_id"):ids[child.get_meta("building_id")]=true
	p.free()
	p=Presenter.new();root.add_child(p);p.setup(w)
	HouseModel.preview_enabled=true
	p.sync_at(Vector2(16,16),25)
	var model=house(p)
	check(is_instance_valid(model) and model.has_node("CasaModelo"),"authored .tscn installed only in target")
	check(signature(model)==original and original.size()==8,"all original collision boxes unchanged")
	var current:Dictionary={};var models:int=0
	for chunk in p.presented.values():
		for child in chunk.get_children():
			if child.has_meta("building_id"):current[child.get_meta("building_id")]=true
			if child.get_meta("authored_house_model",false):models+=1
	check(current==ids and models==1,"site identities preserved and no map extension")
	var courts:int=0
	for chunk in p.presented.values():
		for child in chunk.get_children():
			if not child is MeshInstance3D or child.mesh==null:continue
			for i in range(child.mesh.get_surface_count()):
				var mat:Material=child.get_active_material(i)
				if mat is ShaderMaterial and mat.shader.resource_path=="res://shaders/town_pavement.gdshader":
					if mat.get_shader_parameter("private_court"):
						courts+=1
						for stamp in ["contact_table","contact_chair","contact_bin","contact_bucket","contact_sheet","contact_wash"]:
							var v:Vector4=mat.get_shader_parameter(stamp)
							check(v.z>0 and v.w>0,"actual prop contact anchored: "+stamp)
	check(courts==1,"exactly one authored private court material")
	var bin:Node3D=model.get_node_or_null("CasaModelo/ServiceBin/SingleRustedBin")
	check(is_instance_valid(bin) and bin.get_meta("rusted_bin",false),"one actual rusted CC0 bin fitted")
	var porch:SpotLight3D=model.get_node_or_null("CasaModelo/GalleryNightLamp")
	check(is_instance_valid(porch) and not porch.shadow_enabled and (porch.spot_range<3.8 or is_equal_approx(porch.spot_range,3.8)),"local gallery fixture does not add shadow budget")
	if is_instance_valid(porch):
		Tropical.update_lamps(self,12.0)
		check(not porch.visible,"gallery fixture off in daylight")
		Tropical.update_lamps(self,21.0)
		check(porch.visible and porch.light_energy>0 and porch.get_meta("lens").emission_energy_multiplier>0,"gallery fixture illuminates only at night")
		Tropical.update_lamps(self,12.0)
	var rects:Array=p.presented[Vector2i(-1,0)].get_meta("town_solids",[])
	var detail: Node3D=model.get_node("CasaModelo/PropertyAbandonment")
	var wall_shapes=detail.find_children("*","CollisionShape3D",true,false)
	check(wall_shapes.size()>=3,"actual enclosing wall segments")
	check(detail.has_node("FallenSheetBody") and detail.get_node("FallenSheetBody").get_child_count()==1,"fallen zinc sheet has physical obstruction at post")
	check(rects.size()==old_rects.size()+5+wall_shapes.size(),"original physical props plus table and every wall registered")
	var chair:Node3D=model.get_node_or_null("CasaModelo/ChairAnchor")
	check(is_instance_valid(chair) and chair.has_meta("fallen_chair_bounds"),"actual fallen chair measured")
	if is_instance_valid(chair) and chair.has_meta("fallen_chair_bounds"):
		var chair_bounds:AABB=chair.get_meta("fallen_chair_bounds")
		var col:CollisionShape3D=chair.get_node("ChairBody/ChairCollision")
		check(col.shape.size.is_equal_approx(chair_bounds.size),"fallen chair collision matches imported model")
	var hose:Node3D=model.get_node_or_null("CasaModelo/garden_hose_wall_mounted_01")
	check(is_instance_valid(hose) and hose.get_meta("cc0_source","")=="garden_hose_wall_mounted_01","official hose loaded")
	check(int(hose.get_meta("domestic_triangles",999999))<850,"hose geometry budget respected")
	check(int(chair.get_meta("domestic_triangles",999999))<2000,"chair geometry budget respected")
	check(int(chair.get_meta("domestic_triangles",999999))+int(hose.get_meta("domestic_triangles",999999))<=2500,"new domestic meshes combined budget")
	var corroded:int=0
	for chunk in p.presented.values():
		for node in chunk.get_children():
			if node.get_meta("authored_corroded_boundary",false):corroded+=1
	check(corroded==2,"only the two original boundaries of target property rebuilt")
	var table:Node3D=model.get_node_or_null("CasaModelo/PackingTable")
	check(is_instance_valid(table) and table.has_node("PackingTableBody") and table.has_meta("packing_table_bounds"),"real imported table with measured collision")
	if is_instance_valid(table) and table.has_meta("packing_table_bounds"):
		var measured:AABB=table.get_meta("packing_table_bounds")
		check(measured.size.x<=.63 and measured.size.z<=.99,"table stays inside approved court footprint")
		check(detail.has_node("OpenCaseLining") and detail.has_node("PackedGarments"),"open packing story is actual geometry")
	for shape in wall_shapes:
		check(shape.get_meta("house_boundary",false),"boundary collider does not hide house")
	var under:Vector3=model.to_global(Vector3(-3.65,0,0))
	detail.set_gallery_actor(under)
	check(detail.faded and detail.panels.material_override==detail.faded_zinc,"gallery fades below its actual roof")
	detail.set_gallery_actor(model.to_global(Vector3(-5.0,0,0)))
	check(not detail.faded and detail.panels.material_override==detail.opaque_zinc,"gallery returns to opaque outside")
	for name in ["DamagedGallery","BoardedWindow","GlassShards","RoofLitter","RoofPipes","WallWeeds","ClimbingVine","Suitcases","BrokenGate","IncompleteBarricade"]:
		check(detail.has_node(name),"real mesh present: "+name)
	for name in ["RootedSoil","CaseZippers","RoofDrain","DrainHardware","FallenZincSheet"]:
		check(detail.has_node(name),"revision mesh present: "+name)
		var part:MeshInstance3D=detail.get_node_or_null(name)
		check(is_instance_valid(part) and part.mesh!=null and part.mesh.get_surface_count()>0,"revision geometry valid: "+name)
	for r in old_rects:check(rects.has(r),"existing navigation obstacles preserved")
	var data:Dictionary=w.generate(Vector2i(-1,0));var lot:Dictionary={}
	for r in data.buildings:
		if r.id==SITE:lot=r
	var entrance:Vector2=lot.position+lot.facing*float(lot.door_depth)
	for i in range(old_rects.size(),rects.size()):check(not rects[i].grow(.35).has_point(entrance),"new props clear entrance")
	var tree_count:int=0
	for node in p.presented[Vector2i(-1,0)].get_children():
		if node.get_meta("house_model_tree",false):tree_count+=1
	check(tree_count==1,"tree attached to existing camera cutaway")
	var scene:Node3D=model.get_node("CasaModelo")
	for n in scene.get_children():
		if n.get_meta("grounded",false):check(is_equal_approx(n.position.y,HouseModel.ground(model,lot,p.field,n.position)+.015),"authored prop seated on terrain")
	check(not model.world_detail.visible,"obsolete decoration hidden")
	model.set_world_detail(true)
	check(not model.world_detail.visible,"LOD does not restore obsolete geometry")
	print("HOUSE_CONTRACT ",JSON.stringify({"checks":checks,"failures":failures,"original_colliders":original.size(),"new_solids":rects.size()-old_rects.size(),"models":models}))
	p.free();quit(0 if failures==0 else 1)
