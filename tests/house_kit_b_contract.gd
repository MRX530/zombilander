extends SceneTree
const Preview=preload("res://scripts/open_world/terrain/house_kit_preview.gd")
const Catalog=preload("res://scripts/open_world/terrain/house_kit_catalog.gd")
const Lib=preload("res://scripts/open_world/terrain/house_kit_pieces.gd")
const World=preload("res://scripts/open_world/chunk_world.gd")
const Presenter=preload("res://scripts/open_world/terrain/chunk_presenter.gd")
const Arch=preload("res://scripts/open_world/generation/building_architecture.gd")
var failures:int=0
var checks:int=0
func _initialize():call_deferred("run")
func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:failures+=1;push_error("FAIL: "+label)
func signature(home:Node3D)->Array:
 var out:Array=[]
 for child in home.get_node("SolidVolumes").get_children():out.append([child.position,child.shape.size])
 return out
func run()->void:
 var w=World.new(194,2,64,World.Profile.TOWN_ID)
 var presenter=Presenter.new();root.add_child(presenter);presenter.setup(w);presenter.prediction.enabled=false
 Preview.enabled=false
 for i in range(8):presenter.sync_at(Vector2(-32,16),25)
 var base:Dictionary={}
 for chunk in presenter.presented.values():
  for child in chunk.get_children():
   var id:String=child.get_meta("building_id","")
   if Catalog.PREVIEW.has(id):base[id]=signature(child)
 check(base.size()==3,"all existing lots found")
 presenter.free()
 presenter=Presenter.new();root.add_child(presenter);presenter.setup(w);presenter.prediction.enabled=false
 Preview.enabled=true
 for i in range(8):presenter.sync_at(Vector2(-32,16),25)
 var actual:Dictionary={}
 var variants:Dictionary={}
 var roofs:Dictionary={}
 var fronts:Dictionary={}
 for cell in presenter.presented:
  var chunk:Node3D=presenter.presented[cell]
  for home in chunk.get_children():
   if not home.has_node("HouseKitB"):continue
   var id:String=home.get_meta("building_id")
   check(Catalog.PREVIEW.has(id),"only explicit preview lot")
   var shell:Node3D=home.get_node("HouseKitB")
   var r:Dictionary=shell.get_meta("recipe")
   var lot:Dictionary={}
   for b in w.active[cell].buildings:
    if b.id==id:lot=b;break
   check(not lot.is_empty(),"original lot identity")
   check(signature(home)==base[id],"same building collision")
   check(shell.get_meta("triangles")>=8000,"minimum useful architectural triangle target")
   check(shell.get_meta("triangles")<=18000,"revised experimental safety ceiling; not the final optimization target")
   check(not Arch.describe(lot).flat,"unchanged levels")
   check(r.body==lot.variant,"original body dimensions")
   check(r.front!="gallery" or shell.get_meta("gallery_depth")>=.8,"gallery safe depth")
   if r.front=="gallery":
    var count:int=0
    for n in shell.get_children():
     if n is StaticBody3D:
      count+=1
      var point:Vector2=Preview.world_at(lot,n.position.x,n.position.z)
      var registered:bool=false
      for rect in chunk.get_meta("town_solids",[]):
       if rect.has_point(point):registered=true
      check(registered,"new column registered in navigation")
      check(absf(n.position.x)>Arch.describe(lot).door.x*.5+.25,"clear door corridor")
    check(count==2,"two solid columns")
   actual[id]={"triangles":shell.get_meta("triangles"),"depth":shell.get_meta("gallery_depth"),"ms":shell.get_meta("build_ms")}
   roofs[r.roof]=true;fronts[r.front]=true;variants[r.body]=true
 check(actual.size()==3 and variants.size()==2 and roofs.size()==3 and fronts.size()==3,"three distinct silhouettes and both dimensions")
 check(Lib.mat("wall","cream")==Lib.mat("wall","cream"),"shared material")
 print("M8_B_CONTRACT ",JSON.stringify({"checks":checks,"failures":failures,"houses":actual}))
 presenter.free();quit(0 if failures==0 else 1)
