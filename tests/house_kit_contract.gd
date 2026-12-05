extends SceneTree
const Catalog=preload("res://scripts/open_world/terrain/house_kit_catalog.gd")
const Kit=preload("res://scripts/open_world/terrain/house_kit.gd")
const Architecture=preload("res://scripts/open_world/generation/building_architecture.gd")
const Pilot=preload("res://scripts/open_world/generation/pilot_town.gd")
const Roads=preload("res://scripts/open_world/generation/road_network.gd")
const Heights=preload("res://scripts/open_world/terrain/height_field.gd")
const Spec=preload("res://resources/open_world/scale_v3.tres")
var checks:int=0
var failures:int=0
func _initialize():call_deferred("run")
func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:failures+=1;push_error("FAIL: "+label)
func run()->void:
 var pilot=Pilot.new(194,Roads.new(194),Heights.new(194))
 var lots:Array=[]
 var target:Dictionary={}
 for x in range(Pilot.AREA.position.x,Pilot.AREA.end.x):
  for y in range(Pilot.AREA.position.y,Pilot.AREA.end.y):
   for lot in pilot.describe(Vector2i(x,y)):
    lots.append(lot)
    if lot.id==Catalog.SITE:target=lot
 check(not target.is_empty(),"approved parcel found")
 if target.is_empty():quit(1);return
 var recipes:Dictionary=Catalog.recipes(194,lots)
 check(not recipes.is_empty() and recipes==Catalog.recipes(194,lots),"same seed, same recipes")
 var reversed:Array=lots.duplicate();reversed.reverse()
 check(recipes==Catalog.recipes(194,reversed),"reversed sector order independent")
 check(recipes[Catalog.SITE]==Catalog.FIXED,"approved recipe pinned")
 for a in lots:
  if not Catalog.eligible(a):check(not recipes.has(a.id),"special building excluded");continue
  var recipe:Dictionary=recipes[a.id]
  check(recipe.body==a.variant,"body matches original dimension")
  check(recipe.objects.size()<=2,"object count")
  check(recipe.wear!="zinc_rust" or recipe.roof!="slab","rust only metal")
  check(a.id==Catalog.SITE or recipe.front!="gallery","gallery requires clear parcel")
  for b in lots:
   if Catalog.eligible(b) and Catalog.neighbors(a,b):check(Catalog.signature(recipe)!=Catalog.signature(recipes[b.id]),"neighboring houses differ")
 var profile:Dictionary=Architecture.describe(target)
 check(profile.door.is_equal_approx(Vector2(.9,2.1)),"door contract unchanged")
 check(not profile.flat,"visual slab never creates roof level")
 check(Spec.dimensions("house",0)==Vector3(6,3.6,8) and Spec.dimensions("house",1)==Vector3(7,4,9),"both physical dimensions unchanged")
 var scene:PackedScene=load("res://scenes/art/casa_modelo.tscn")
 var original:Node3D=scene.instantiate()
 var rebuilt:Node3D=scene.instantiate()
 root.add_child(original);root.add_child(rebuilt)
 check(Kit.install(rebuilt,target),"fixed recipe assembles geometry")
 var count:int=0
 var tris:int=0
 for source in original.get_node("Architecture").find_children("*","MeshInstance3D",true,false):
  var relative:NodePath=original.get_path_to(source)
  var node:MeshInstance3D=rebuilt.get_node(relative)
  check(source.transform==node.transform,"same mesh transform")
  check(source.mesh.get_surface_count()==node.mesh.get_surface_count(),"same surface count")
  var data:Dictionary=Kit.partition(source.mesh,str(source.name),profile)
  check(data==Kit.partition(source.mesh,str(source.name),profile),"cached independent piece meshes")
  for p in data.pieces:
   check(p.mesh.get_surface_count()==1 and p.origin==Vector3.ZERO,"independent metric piece")
   check(Catalog.FAMILIES.has(p.family),"catalogued piece")
   var bounds:AABB=p.aabb
   check(source.mesh.get_aabb().grow(.001).encloses(bounds),"piece remains in approved source bounds")
   # All extracted parts remain on the source parcel; the pre-approved
   # lateral gallery and roof overhang are intentionally retained.
   count+=1
  for s in range(source.mesh.get_surface_count()):
   var before:Array=source.mesh.surface_get_arrays(s)
   var after:Array=node.mesh.surface_get_arrays(s)
   check(Kit.source_indices(before)==Kit.source_indices(after),"same triangle order")
   check(source.mesh.surface_get_material(s)==node.mesh.surface_get_material(s),"shared material instance")
   check(before[Mesh.ARRAY_VERTEX]==after[Mesh.ARRAY_VERTEX],"same vertex positions")
   check(before[Mesh.ARRAY_TEX_UV]==after[Mesh.ARRAY_TEX_UV],"same metric UVs")
   tris+=int(Kit.source_indices(after).size()/3)
 check(tris==12700,"approved 12,700 triangle budget")
 check(rebuilt.get_meta("kit_triangles")==tris,"measured assembled triangle total")
 check(rebuilt.get_meta("kit_groups")==13,"approved material batch count retained")
 print("HOUSE_KIT_CONTRACT ",JSON.stringify({"checks":checks,"failures":failures,"pieces":count,"triangles":tris,"groups":rebuilt.get_meta("kit_groups"),"families":rebuilt.get_meta("kit_pieces"),"recipes":recipes.size(),"assembly_ms":rebuilt.get_meta("kit_build_ms")}))
 original.free();rebuilt.free();quit(0 if failures==0 else 1)
