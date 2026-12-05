extends RefCounted
## Three isolated recipe previews; actual streamed houses, never a standalone render.
const Catalog=preload("res://scripts/open_world/terrain/house_kit_catalog.gd")
const Lib=preload("res://scripts/open_world/terrain/house_kit_pieces.gd")
const Arch=preload("res://scripts/open_world/generation/building_architecture.gd")
const HouseModel=preload("res://scripts/open_world/terrain/house_model.gd")
const Yard=preload("res://scripts/open_world/terrain/yard_dressing.gd")
const Roads=preload("res://scripts/open_world/generation/road_network.gd")
static var enabled:bool=false
static var assembled:Dictionary={}
static var posts:Dictionary={}
static func active()->bool:
 return enabled or "--kit-b" in OS.get_cmdline_user_args()
static func world_at(lot:Dictionary,x:float,z:float)->Vector2:
 return lot.position+Vector2(x,z).rotated(-float(lot.yaw))
static func safe(lot:Dictionary,all:Array,roads,chunk:Node3D,rect:Rect2)->bool:
 var tile:=Rect2(Vector2(lot.cell)*32.0,Vector2.ONE*32.0).grow(-.18)
 var corners=[rect.position,rect.end,Vector2(rect.end.x,rect.position.y),Vector2(rect.position.x,rect.end.y)]
 for p in corners:
  if not tile.has_point(p) or roads.reserved(p.x,p.y,.25):return false
 for other in all:
  if other.id!=lot.id and rect.grow(.25).intersects(Rect2(other.position-other.footprint*.5,other.footprint)):return false
 for solid in chunk.get_meta("town_solids",[]):
  if rect.grow(.16).intersects(solid):return false
 for tree in chunk.get_meta("art_trees",[]):
  if rect.grow(.55).has_point(tree.position):return false
 for prop in chunk.get_meta("roadside_props",[]):
  if rect.grow(.15).intersects(prop.rect):return false
 return true
static func world_rect(lot:Dictionary,at:Vector2,extent:Vector2)->Rect2:
 var p:Vector2=world_at(lot,at.x,at.y)
 var yaw:float=lot.yaw
 var e:=Vector2(absf(cos(yaw))*extent.x+absf(sin(yaw))*extent.y,absf(sin(yaw))*extent.x+absf(cos(yaw))*extent.y)
 return Rect2(p-e*.5,e)
static func clearance(lot:Dictionary,all:Array,roads,chunk:Node3D,p:Dictionary,kind:String)->float:
 if kind=="plain":return 0.0
 for depth in ([1.30,1.0,.80] if kind=="gallery" else [.65,.42]):
  var rect:=world_rect(lot,Vector2(0,p.depth*.5+depth*.5),Vector2(p.width-.12,depth))
  if safe(lot,all,roads,chunk,rect):return depth
 return -1.0
static func add_module(groups:Dictionary,module:Dictionary,at:Vector3=Vector3.ZERO,yaw:float=0.0)->void:
 var t:=Transform3D(Basis(Vector3.UP,yaw),at)
 for role in module:
  if not groups.has(role):
   var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES);groups[role]=st
  groups[role].append_from(module[role],0,t)
static func build(p:Dictionary,r:Dictionary,depth:float)->Dictionary:
 var key:Array=[p.width,p.depth,p.wall_height,p.height,r.roof,r.front,r.door,r.windows,depth]
 if assembled.has(key):return assembled[key]
 var w:float=p.width;var d:float=p.depth;var h:float=p.wall_height
 var win_w:float=p.window_width;var win_h:float=p.window_height
 var sill:float=p.window_y-win_h*.5
 var groups:Dictionary={}
 # All wall runs and openings are derived from the authoritative profile.
 var front:Array=[Vector4(-p.window_offset,sill,win_w,win_h),Vector4(0,0,p.door.x,p.door.y),Vector4(p.window_offset,sill,win_w,win_h)]
 add_module(groups,Lib.wall_run(w,h,front),Vector3(0,0,d*.5))
 add_module(groups,Lib.door(p.door.x,p.door.y,r.door),Vector3(0,0,d*.5))
 for s in [-1.0,1.0]:
  add_module(groups,Lib.window(win_w,win_h,r.windows,s<0),Vector3(s*p.window_offset,p.window_y,d*.5))
 var back:Array=[Vector4(-p.window_offset,sill,win_w,win_h),Vector4(p.window_offset,sill,win_w,win_h)]
 add_module(groups,Lib.wall_run(w,h,back),Vector3(0,0,-d*.5),PI)
 for s in [-1.0,1.0]:
  add_module(groups,Lib.window(win_w,win_h,r.windows,s>0),Vector3(-s*p.window_offset,p.window_y,-d*.5),PI)
  var span:float=d-.48
  var offsets:Array=[-span*.26,span*.26]
  var openings:Array=[]
  for x in offsets:openings.append(Vector4(x,sill,win_w,win_h))
  var yaw:float=s*PI*.5
  var origin:=Vector3(s*w*.5,0,0)
  add_module(groups,Lib.wall_run(span,h,openings),origin,yaw)
  for x in offsets:
   add_module(groups,Lib.window(win_w,win_h,r.windows,x<0 and s>0),origin+Basis(Vector3.UP,yaw)*Vector3(x,p.window_y,0),yaw)
 add_module(groups,Lib.roof(w,d,h,p.height,r.roof))
 add_module(groups,Lib.front(w,h,r.front,maxf(0,depth)),Vector3(0,0,d*.5))
 var result:Dictionary={}
 for role in groups:result[role]=groups[role].commit()
 assembled[key]=result
 return result
static func count_triangles(mesh:Mesh)->int:
 var n:int=0
 for i in range(mesh.get_surface_count()):
  var a:Array=mesh.surface_get_arrays(i)
  n+=int((a[Mesh.ARRAY_INDEX].size() if a[Mesh.ARRAY_INDEX]!=null and not a[Mesh.ARRAY_INDEX].is_empty() else a[Mesh.ARRAY_VERTEX].size())/3)
 return n
static func add_post(home:Node3D,shell:Node3D,lot:Dictionary,field,p:Dictionary,depth:float,sign_value:float)->int:
 var x:float=sign_value*(p.width*.5-.25)
 var z:float=p.depth*.5+depth-.15
 var base:float=HouseModel.ground(home,lot,field,Vector3(x,0,z))
 var top:float=p.wall_height-.19-sin(.12)*depth*.5-.10
 var h:float=top-base
 var body:=StaticBody3D.new();body.name="GalleryColumn";shell.add_child(body)
 body.position=Vector3(x,base+h*.5,z)
 var shape:=BoxShape3D.new();shape.size=Vector3(.24,h,.24)
 var col:=CollisionShape3D.new();col.shape=shape;body.add_child(col)
 var key:float=snappedf(h,.01)
 if not posts.has(key):
  var mesh:=BoxMesh.new();mesh.size=Vector3(.24,key,.24);posts[key]=mesh
 var visual:=MeshInstance3D.new();visual.mesh=posts[key];visual.material_override=Lib.mat("trim","cream");body.add_child(visual)
 # Register the existing exact physical column; base/capital sit within its envelope.
 var groups:Dictionary={}
 Lib.bevel(groups,"trim",Vector3(0,-h*.5+.10,0),Vector3(.24,.20,.24),.018)
 Lib.bevel(groups,"trim",Vector3(0,h*.5-.065,0),Vector3(.24,.13,.24),.012)
 var trim:=MeshInstance3D.new();trim.mesh=groups["trim"].commit();trim.material_override=Lib.mat("trim","cream");body.add_child(trim)
 HouseModel.register_solid(home,lot,Vector3(x,0,z),Vector2(.24,.24))
 return 12+count_triangles(trim.mesh)
# Ground-conforming visual-only narrow contact strips, never across the doorway.
static func contact_skirt(home:Node3D,shell:Node3D,lot:Dictionary,all:Array,field,roads,p:Dictionary)->int:
 var g:Dictionary={}
 var st:=Lib.batch(g,"soil")
 var strips:int=0
 for side in range(4):
  var yaw:float=side*PI*.5
  var basis:=Basis(Vector3.UP,yaw)
  var span:float=p.width if side%2==0 else p.depth
  var edge:float=(p.depth if side%2==0 else p.width)*.5
  var count:int=ceili(span/.40)
  for i in range(count):
   var x:float=-span*.5+(i+.5)*span/count
   if side==0 and absf(x)<p.door.x*.5+.35:continue
   var center:Vector3=basis*Vector3(x,0,edge+.16)
   if not safe(lot,all,roads,home.get_parent(),world_rect(lot,Vector2(center.x,center.z),Vector2(.22,.22))):continue
   var pts:Array[Vector3]=[]
   for offset in [Vector2(-span/count*.5,0),Vector2(span/count*.5,0),Vector2(span/count*.5,.26),Vector2(-span/count*.5,.26)]:
    var v:Vector3=basis*Vector3(x+offset.x,0,edge+.02+offset.y)
    v.y=HouseModel.ground(home,lot,field,v)+.018
    pts.append(v)
   Lib.quad(st,pts[0],pts[1],pts[2],pts[3],Vector3.UP)
   strips+=1
 if strips==0:return 0
 var n:=MeshInstance3D.new();n.name="TerrainContact";n.mesh=st.commit();n.material_override=Lib.mat("soil","cream");shell.add_child(n)
 return count_triangles(n.mesh)
# Small clusters of low weeds and leaf litter, cosmetic and terrain conforming.
# Keep all points outside the shell and existing reserved access.
static func yard_edges(home:Node3D,shell:Node3D,lot:Dictionary,all:Array,field,roads,p:Dictionary)->void:
 var g:Dictionary={}
 var rng:=RandomNumberGenerator.new()
 rng.seed=hash([lot.id,194,41])
 for side in range(4):
  var basis:=Basis(Vector3.UP,side*PI*.5)
  var span:float=p.width if side%2==0 else p.depth
  var edge:float=(p.depth if side%2==0 else p.width)*.5
  for i in range(7):
   var x:float=lerpf(-span*.44,span*.44,float(i)/6.0)
   if side==0:continue
   var center:Vector3=basis*Vector3(x,0,edge+.46)
   if not safe(lot,all,roads,home.get_parent(),world_rect(lot,Vector2(center.x,center.z),Vector2(.38,.38))):continue
   for j in range(8):
    var v:Vector3=center+Vector3(rng.randf_range(-.13,.13),0,rng.randf_range(-.13,.13))
    v.y=HouseModel.ground(home,lot,field,v)+.015
    var angle:float=rng.randf_range(0,TAU)
    var axis:=Vector3(cos(angle),0,sin(angle))
    var height:float=rng.randf_range(.12,.38)
    var tip:Vector3=v+Vector3.UP*height+axis*.09
    var st:=Lib.batch(g,"weed_dark" if j%3==0 else "weed")
    Lib.tri(st,v-axis*.026,v+axis*.026,tip,Vector3.UP)
 if g.is_empty():return
 for role in g:
  var n:=MeshInstance3D.new()
  n.name="Yard_"+role
  n.mesh=g[role].commit()
  var mat:=StandardMaterial3D.new()
  mat.albedo_color=Color("#4d5935") if role=="weed_dark" else Color("#788052")
  mat.cull_mode=BaseMaterial3D.CULL_DISABLED
  mat.roughness=1.0
  n.material_override=mat
  shell.add_child(n)
static func mount(home:Node3D,lot:Dictionary,all:Array,field,roads)->bool:
 if not active() or field.world_seed!=194 or not Catalog.PREVIEW.has(lot.id) or home.has_node("HouseKitB"):return false
 if not Catalog.eligible(lot):return false
 var start:int=Time.get_ticks_usec()
 var p:Dictionary=Arch.describe(lot)
 var recipe:Dictionary=Catalog.PREVIEW[lot.id]
 var depth:float=clearance(lot,all,roads,home.get_parent(),p,recipe.front)
 if depth<0:
  push_error("FAIL: phase B selected facade has insufficient parcel clearance "+lot.id)
  return false
 if int(lot.variant)!=int(recipe.body):
  push_error("FAIL: phase B variant mismatch "+lot.id)
  return false
 # Hide old graphics only, not their structural collision, door or foundation.
 for child in home.get_children():
  if not child is Node3D or child is CollisionObject3D:continue
  if child is MeshInstance3D and child.position.y<0.0:
   child.material_override=Lib.mat("plinth",recipe.paint)
   continue
  child.hide()
 home.set_meta("authored_house_model",true)
 var shell:=Node3D.new();shell.name="HouseKitB";home.add_child(shell)
 var total:int=0
 for role in build(p,recipe,depth):
  var mesh:Mesh=build(p,recipe,depth)[role]
  var n:=MeshInstance3D.new();n.name="Kit_"+role;n.mesh=mesh;n.material_override=Lib.mat(role,recipe.paint);shell.add_child(n)
  total+=count_triangles(mesh)
 if recipe.roof=="slab":
  var tank:Dictionary=Lib.tank_closed()
  for role in tank:
   var item:=MeshInstance3D.new();item.name="ClosedTinaco_"+role;item.mesh=tank[role]
   item.position=Vector3(-p.width*.24,p.wall_height+.32,-p.depth*.26)
   item.material_override=Lib.mat(role,recipe.paint);shell.add_child(item);total+=count_triangles(item.mesh)
 if recipe.front=="gallery":
  for s in [-1.0,1.0]:total+=add_post(home,shell,lot,field,p,depth,s)
 total+=contact_skirt(home,shell,lot,all,field,roads,p)
 yard_edges(home,shell,lot,all,field,roads,p)
 shell.set_meta("recipe",recipe)
 shell.set_meta("triangles",total)
 shell.set_meta("gallery_depth",depth)
 shell.set_meta("build_ms",float(Time.get_ticks_usec()-start)/1000.0)
 return true
