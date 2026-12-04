extends SceneTree
const Tile=preload("res://scripts/open_world/terrain/house_tile_variant.gd")
const World=preload("res://scripts/open_world/chunk_world.gd")
const Presenter=preload("res://scripts/open_world/terrain/chunk_presenter.gd")
var checks:int=0
var failures:int=0
func _initialize():call_deferred("run")
func check(ok:bool,label:String):
 checks+=1
 if not ok:failures+=1;push_error("FAIL "+label)
func build(w:World,on:bool):
 Tile.enabled=on
 var p=Presenter.new();root.add_child(p);p.setup(w);p.sync_at(Vector2(16,16),25);return p
func signatures(p):
 var result:Dictionary={}
 for chunk in p.presented.values():
  for h in chunk.get_children():
   if not h.has_meta("building_id"):continue
   var boxes:Array=[]
   if "collision" in h:
    for c in h.collision.get_children():boxes.append([c.position,c.shape.size])
   result[h.get_meta("building_id")]=[h.position,h.rotation,boxes]
 return result
func home(p):
 for h in p.presented[Vector2i(-1,0)].get_children():
  if h.get_meta("building_id","")==Tile.SITE:return h
 return null
func run():
 check(Tile.enabled,"selected tile variant enabled by default")
 var w=World.new(194,2,64,World.Profile.TOWN_ID)
 var p=build(w,false);var original:Dictionary=signatures(p);var solids:Array=p.presented[Vector2i(-1,0)].get_meta("town_solids",[]).duplicate();p.free()
 p=build(w,true);var current:Dictionary=signatures(p)
 check(current==original,"identities, transforms and original building colliders preserved")
 var h=home(p);var m:Node3D=h.get_node_or_null("CasaTejas")
 check(is_instance_valid(m),"tile house exists")
 check(h.collision.get_child_count()==8,"all eight original solid volumes")
 var count:int=0;var green:int=0
 for chunk in p.presented.values():
  for child in chunk.get_children():
   if child.get_meta("authored_tile_model",false):count+=1
   if child.has_node("CasaModelo"):green+=1
 check(count==1 and green==1,"one tile property and unchanged green house")
 check(not h.world_detail.visible,"obsolete detail hidden")
 h.set_world_detail(true);check(not h.world_detail.visible,"LOD cannot restore obsolete detail")
 var now:Array=p.presented[Vector2i(-1,0)].get_meta("town_solids",[])
 for old in solids:check(now.has(old),"original navigation rect preserved")
 print("NEW_BOUNDS ",now.filter(func(r):return not solids.has(r)))
 check(now.size()==solids.size()+8,"two boundaries, measured chair, terrace garden, bench, entry posts and court return registered")
 var lot:Dictionary={}
 for candidate in w.generate(Vector2i(-1,0)).buildings:
  if candidate.id==Tile.SITE:lot=candidate
 var entrance:Vector2=lot.position+lot.facing*float(lot.door_depth)
 for rect in now:
  if not solids.has(rect):check(not rect.grow(.45).has_point(entrance),"new wall leaves entrance clear")
 for name in ["ClayTiles","HipRidgeCaps","ExposedBattens","RoofDeck","SandStucco","LimeTrim","FoundationTrim","Shutters","ForgedGrilles","RecessedGlass","EntryCanopy","CanopyBrackets","GardenDebris","BoundaryMasonry","BoundaryCaps","PatioBreezeBlocks","CornerVine","FallenClay","ServiceCourt","Downpipe","MasonryBacking","HangingLaundry","DryingBrackets","DryingLine"]:
  var n:MeshInstance3D=m.get_node_or_null(name)
  check(is_instance_valid(n) and n.mesh!=null and n.mesh.get_surface_count()>0,"mesh "+name)
 check(m.has_node("ServiceChair/ChairSolid"),"imported chair has measured collision")
 check(m.has_node("garden_hose_wall_mounted_01"),"official wall-mounted hose")
 check(int(m.get_node("ServiceChair").get_meta("chair_triangles",999999))<10000,"chair mesh budget")
 var custom_court_walls:int=0
 for chunk in p.presented.values():
  for child in chunk.get_children():
   if child.get_meta("tile_court_boundary",false):custom_court_walls+=1
 check(custom_court_walls==2,"only two target forecourt walls rebuilt")
 check(m.has_node("ServiceGateReturnSolid") and m.has_node("ServiceGateIron"),"front return encloses the service yard")
 check(m.has_node("FrontSpallBricks") and m.has_node("FrontSpallMortar") and m.has_node("WeatheredCourtEdge"),"real facade and slab fracture geometry")
 check(m.has_node("EntryColumns") and m.has_node("EntryColumnFeet"),"load-bearing porch posts modelled")
 var court_mat:ShaderMaterial=m.get_node("ServiceCourt").mesh.surface_get_material(0)
 for param in ["contact_planter","contact_wash","contact_boundary","contact_chair"]:
  var c:Vector4=court_mat.get_shader_parameter(param)
  check(c.z>0 and c.w>0,"contact comes from real fixture: "+param)
 check(m.get_node("SandStucco").mesh.surface_get_material(0).get_shader_parameter("facade_relief")!=null,"unique facade relief bound to plaster")
 check(m.has_node("RootedSoil"),"front regrowth rooted on soil")
 check(m.has_node("TerraceBenchSolid") and m.has_node("TerraceBenchWood") and m.has_node("ShutterHardware") and m.has_node("SplinteredShutter"),"measured bench and damaged shutter meshes present")
 check(m.has_node("TerraceGardenSolid") and m.has_node("TerraceRaisedBed") and m.has_node("TerraceGarden"),"terrace bed and actual obstruction present")
 check(m.has_node("TerraceEdging") and m.has_node("TerracottaTrim"),"specific terracotta trim and garden edging")
 check(int(m.get_meta("missing_tiles",0))>=3,"real absent tiles")
 check(int(m.get_meta("hip_caps",0))>=25,"ridge caps on five seams")
 check(int(m.get_meta("roof_triangles",999999))<7000,"roof mesh budget")
 print("TILE_CONTRACT ",JSON.stringify({"checks":checks,"failures":failures,"roof_triangles":m.get_meta("roof_triangles"),"missing_tiles":m.get_meta("missing_tiles"),"ridge_caps":m.get_meta("hip_caps")}));p.free();quit(0 if failures==0 else 1)
