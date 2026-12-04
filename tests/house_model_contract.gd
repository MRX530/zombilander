extends SceneTree
const World=preload("res://scripts/open_world/chunk_world.gd")
const Presenter=preload("res://scripts/open_world/terrain/chunk_presenter.gd")
const HouseModel=preload("res://scripts/open_world/terrain/house_model.gd")
const Nav=preload("res://scripts/open_world/navigation/local_routes.gd")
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
					if mat.get_shader_parameter("private_court"):courts+=1
	check(courts==1,"exactly one authored private court material")
	var bin:Node3D=model.get_node_or_null("CasaModelo/ServiceBin/SingleRustedBin")
	check(is_instance_valid(bin) and bin.get_meta("rusted_bin",false),"one actual rusted CC0 bin fitted")
	var rects:Array=p.presented[Vector2i(-1,0)].get_meta("town_solids",[])
	var detail: Node3D=model.get_node("CasaModelo/PropertyAbandonment")
	var wall_shapes=detail.find_children("*","CollisionShape3D",true,false)
	check(wall_shapes.size()>=3,"actual enclosing wall segments")
	check(rects.size()==old_rects.size()+4+wall_shapes.size(),"original four physical props plus every new wall registered")
	for shape in wall_shapes:
		check(shape.get_meta("house_boundary",false),"boundary collider does not hide house")
	var under:Vector3=model.to_global(Vector3(-3.65,0,0))
	detail.set_gallery_actor(under)
	check(detail.faded and detail.panels.material_override==detail.faded_zinc,"gallery fades below its actual roof")
	detail.set_gallery_actor(model.to_global(Vector3(-5.0,0,0)))
	check(not detail.faded and detail.panels.material_override==detail.opaque_zinc,"gallery returns to opaque outside")
	for name in ["DamagedGallery","BoardedWindow","GlassShards","RoofLitter","RoofPipes","WallWeeds","ClimbingVine","Suitcases","BrokenGate","IncompleteBarricade"]:
		check(detail.has_node(name),"real mesh present: "+name)
	for name in ["RootedSoil","CaseZippers","RoofDrain","DrainHardware"]:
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
