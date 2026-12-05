extends RefCounted
## Metric mesh modules. Immutable source meshes cached by geometry, never by site.
## +Z front, Y up. Modules carry their actual local origin and sockets.
const Finish=preload("res://scripts/open_world/terrain/house_model_finish.gd")
const Photo=preload("res://scripts/open_world/terrain/photographic_surfaces.gd")
const Roofs=preload("res://scripts/open_world/terrain/residential_roofs.gd")
static var meshes:Dictionary={}
static var finishes:Dictionary={}
static var tank_mesh:Mesh
static func mat(role:String,paint:String)->Material:
 var key:String=role+":"+paint if role=="wall" else role
 if finishes.has(key):return finishes[key]
 var colors={"cream":Color("#b2a589"),"green":Color("#69816b"),"blue_grey":Color("#849598"),"terracotta":Color("#a88c78"),"cement":Color("#92948a")}
 var m:Material
 match role:
  "wall":m=Finish.material("kit_"+key,"wall","wall_normal",colors[paint],0.0)
  "trim":m=Finish.material("kit_trim","cream","wall_normal",Color("#a9a28e"),0.0)
  "plinth":m=Finish.material("kit_plinth","plinth","wall_normal",Color("#777a68"),1.0)
  "concrete":m=Finish.material("kit_concrete","concrete","concrete_normal",Color("#858175"),2.0)
  "zinc":m=Roofs.material_for(1)
  "rust":m=Finish.material("kit_rust","zinc","zinc_normal",Color("#77776b"),3.0)
  "iron":m=Finish.material("kit_iron","zinc","zinc_normal",Color("#57594f"),5.0)
  "wood":m=Photo.architecture("wood_planks",Color("#8c7960"),.85)
  "brick":m=Photo.architecture("brick",Color("#96785d"),.65)
  "glass":
   var dark:=StandardMaterial3D.new();dark.albedo_color=Color("#303b39");dark.roughness=.55;m=dark
  _:
   var plastic:=StandardMaterial3D.new();plastic.albedo_color=Color("#343b35");plastic.roughness=.88;m=plastic
 if m==null:
  var fallback:=StandardMaterial3D.new();fallback.albedo_color=Color("#918675");fallback.roughness=.94;m=fallback
 finishes[key]=m
 return m
static func batch(groups:Dictionary,role:String)->SurfaceTool:
 if not groups.has(role):
  var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES);groups[role]=st
 return groups[role]
static func tri(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,n:Vector3)->void:
 if (c-a).cross(b-a).dot(n)<0:
  var temp:=b;b=c;c=temp
 for v in [a,b,c]:
  st.set_normal(n)
  var uv:Vector2=Vector2(v.x,v.z) if absf(n.y)>.5 else (Vector2(v.z,v.y) if absf(n.x)>.5 else Vector2(v.x,v.y))
  st.set_uv(uv)
  st.add_vertex(v)
static func quad(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,d:Vector3,n:Vector3)->void:
 tri(st,a,b,c,n);tri(st,a,c,d,n)
static func box(g:Dictionary,role:String,at:Vector3,size:Vector3,basis:Basis=Basis.IDENTITY)->void:
 if minf(size.x,minf(size.y,size.z))<.001:return
 var st:=batch(g,role)
 var v:Array[Vector3]=[]
 for z in [-1.0,1.0]:
  for y in [-1.0,1.0]:
   for x in [-1.0,1.0]:v.append(at+basis*(Vector3(x,y,z)*size*.5))
 var faces=[[0,2,3,1],[4,5,7,6],[0,4,6,2],[1,3,7,5],[0,1,5,4],[2,6,7,3]]
 var normals=[Vector3.FORWARD,Vector3.BACK,Vector3.LEFT,Vector3.RIGHT,Vector3.DOWN,Vector3.UP]
 for i in range(6):
  var f:Array=faces[i];quad(st,v[f[0]],v[f[1]],v[f[2]],v[f[3]],basis*normals[i])
static func finish(key:Array,g:Dictionary)->Dictionary:
 var result:Dictionary={}
 for role in g:
  var st:SurfaceTool=g[role]
  st.generate_tangents()
  result[role]=st.commit()
 meshes[key]=result
 return result
static func face(g:Dictionary,role:String,u:float,y:float,z:float,w:float,h:float,d:float)->void:
 box(g,role,Vector3(u,y,z),Vector3(w,h,d))
## Wall run has true apertures; corner overlap avoided by shortened side runs.
static func wall_run(length:float,h:float,openings:Array)->Dictionary:
 var key:Array=["wall",length,h,openings]
 if meshes.has(key):return meshes[key]
 var g:Dictionary={}
 var cursor:float=-length*.5
 for opening in openings:
  var u:float=opening.x
  var lower:float=opening.y
  var w:float=opening.z
  var height:float=opening.w
  var left:float=u-w*.5;var right:float=u+w*.5
  face(g,"wall",(cursor+left)*.5,h*.5,-.12,left-cursor,h,.24)
  face(g,"plinth",(cursor+left)*.5,.23,.005,left-cursor,.46,.035)
  face(g,"wall",u,lower*.5,-.12,w,lower,.24)
  if lower>.45:face(g,"plinth",u,.23,.005,w,.46,.035)
  face(g,"wall",u,(lower+height+h)*.5,-.12,w,h-lower-height,.24)
  cursor=right
 face(g,"wall",(cursor+length*.5)*.5,h*.5,-.12,length*.5-cursor,h,.24)
 face(g,"plinth",(cursor+length*.5)*.5,.23,.005,length*.5-cursor,.46,.035)
 return finish(key,g)
static func window(w:float,h:float,kind:String,boarded:bool)->Dictionary:
 var key:Array=["window",w,h,kind,boarded]
 if meshes.has(key):return meshes[key]
 var g:Dictionary={}
 face(g,"glass",0,0,-.17,w-.04,h-.04,.025)
 for s in [-1.0,1.0]:
  face(g,"trim",s*(w*.5+.05),0,.015,.10,h+.20,.14)
  face(g,"trim",0,s*(h*.5+.05),.015,w+.20,.10,.14)
 face(g,"concrete",0,-h*.5-.09,.07,w+.28,.12,.28)
 if kind=="wood":
  for s in [-1.0,1.0]:
   face(g,"wood",s*w*.25,0,-.03,w*.46,h-.05,.08)
   for i in range(5):face(g,"wood",s*w*.25,-h*.5+.12+i*(h-.24)/4,.025,w*.43,.055,.045)
 else:
  if kind=="aluminium_grille":
   for i in range(6):face(g,"iron",0,-h*.5+.085+float(i)*(h-.17)/5,-.07,w-.12,.047,.07)
  for i in range(6):face(g,"iron",(float(i)/5-.5)*(w-.10),0,.09,.023,h,.031)
  for s in [-1.0,1.0]:face(g,"iron",0,s*h*.27,.09,w,.028,.04)
 if boarded:
  for i in range(3):box(g,"wood",Vector3(0,-h*.31+i*h*.31,.17),Vector3(w+.12,.14,.045),Basis(Vector3.BACK,[-.06,.035,-.09][i]))
 return finish(key,g)
static func door(w:float,h:float,kind:String)->Dictionary:
 var key:Array=["door",w,h,kind]
 if meshes.has(key):return meshes[key]
 var g:Dictionary={}
 for s in [-1.0,1.0]:face(g,"trim",s*(w*.5+.055),h*.5,.02,.11,h,.16)
 face(g,"trim",0,h+.065,.02,w+.22,.13,.18)
 # Door leaf open inward, outside the clear metric passage. No extra collider.
 box(g,"wood" if kind=="wood" else "iron",Vector3(-w*.5-.045,h*.49,-w*.46),Vector3(.07,h*.96,w*.88))
 for y in [.35,h*.55,h*.85]:
  box(g,"iron" if kind=="reinforced" else "wood",Vector3(-w*.5-.09,y,-w*.46),Vector3(.025,.095,w*.76))
 box(g,"iron",Vector3(-w*.5-.09,h*.48,-w*.75),Vector3(.065,.035,.085))
 return finish(key,g)
static func roof(w:float,d:float,h:float,total:float,kind:String)->Dictionary:
 var key:Array=["roof",w,d,h,total,kind]
 if meshes.has(key):return meshes[key]
 var g:Dictionary={}
 var x:float=w*.5+.12;var z:float=d*.5+.12
 var rise:float=total-h-.055
 if kind=="slab":
  box(g,"concrete",Vector3(0,h+.10,0),Vector3(w+.24,.20,d+.24))
  for s in [-1.0,1.0]:
   box(g,"wall",Vector3(s*(x-.09),h+.40,0),Vector3(.18,.40,2*z-.36))
   box(g,"wall",Vector3(0,h+.40,s*(z-.09)),Vector3(2*x,.40,.18))
   box(g,"trim",Vector3(s*(x-.09),h+.63,0),Vector3(.22,.06,2*z-.36))
   box(g,"trim",Vector3(0,h+.63,s*(z-.09)),Vector3(2*x,.06,.22))
  box(g,"concrete",Vector3(-w*.24,h+.26,-d*.26),Vector3(1.30,.12,1.30))
 else:
  var st:=batch(g,"zinc" if kind=="gable_zinc" else "rust")
  var a:=Vector3(-x,h,-z);var b:=Vector3(x,h,-z);var c:=Vector3(x,h,z);var e:=Vector3(-x,h,z)
  if kind=="gable_zinc":
   var r0:=Vector3(0,h+rise,-z);var r1:=Vector3(0,h+rise,z)
   Roofs.panel(st,b,c,r1,r0);Roofs.panel(st,e,a,r0,r1);Roofs.seam(st,r0,r1)
   for s in [-1.0,1.0]:
    var at:float=s*d*.5
    tri(batch(g,"wall"),Vector3(-w*.5,h,at),Vector3(w*.5,h,at),Vector3(0,h+rise,at),Vector3(0,0,s))
    for side in [-1.0,1.0]:
     var length:float=Vector2(x,rise).length()
     box(g,"trim",Vector3(side*x*.5,h+rise*.5,s*z),Vector3(length,.13,.075),Basis(Vector3.BACK,-side*atan2(rise,x)))
  else:
   # One continuous roof plane, high edge on the right, closed attic.
   var high0:=b+Vector3.UP*rise;var high1:=c+Vector3.UP*rise
   Roofs.panel(st,e,a,high0,high1)
   for s in [-1.0,1.0]:
    var at:float=s*d*.5
    tri(batch(g,"wall"),Vector3(-w*.5,h,at),Vector3(w*.5,h,at),Vector3(w*.5,h+rise,at),Vector3(0,0,s))
    box(g,"trim",Vector3(0,h+rise*.5,s*z),Vector3(Vector2(2*x,rise).length(),.13,.075),Basis(Vector3.BACK,atan2(rise,2*x)))
   box(g,"wall",Vector3(w*.5-.12,h+rise*.5,0),Vector3(.24,rise,d))
   box(g,"trim",Vector3(x,h+rise-.065,0),Vector3(.08,.13,2*z))
  quad(st,a,e,c,b,Vector3.DOWN)
  box(g,"trim",Vector3(-x,h-.06,0),Vector3(.10,.12,2*z))
  if kind=="gable_zinc":box(g,"trim",Vector3(x,h-.06,0),Vector3(.10,.12,2*z))
 return finish(key,g)
static func front(w:float,h:float,kind:String,depth:float)->Dictionary:
 var key:Array=["front",w,h,kind,depth]
 if meshes.has(key):return meshes[key]
 var g:Dictionary={}
 if kind=="plain":
  face(g,"trim",0,h-.105,.045,w,.18,.09)
  for s in [-1.0,1.0]:face(g,"trim",s*(w*.5-.14),h*.5,.035,.20,h,.08)
 else:
  var canopy_y:float=h-.19
  var roof_width:float=w-.12 if kind=="gallery" else w*.88
  var slope:float=.12 if kind=="gallery" else .065
  var tilt:=Basis(Vector3.RIGHT,slope)
  box(g,"zinc" if kind=="gallery" else "concrete",Vector3(0,canopy_y,depth*.5),Vector3(roof_width,.13,depth),tilt)
  box(g,"trim",Vector3(0,canopy_y-sin(slope)*depth*.5-.07,depth-.04),Vector3(roof_width,.17,.085))
  for s in [-1.0,1.0]:
   var x:float=s*(roof_width*.5-.19)
   if kind=="gallery":
    # Visible column tops align with a real terrain-adjusted post below.
    box(g,"trim",Vector3(x,canopy_y-.19,depth-.15),Vector3(.30,.17,.30))
   else:
    box(g,"iron",Vector3(x,canopy_y-.23,depth*.4),Vector3(.07,.08,depth*.85),Basis(Vector3.RIGHT,-.57))
    for j in range(6):face(g,"iron",s*(w*.27)+(j-2.5)*.13,1.45,.20,.021,.95,.035)
 return finish(key,g)
static func tank()->Mesh:
 if tank_mesh!=null:return tank_mesh
 # The approved actual ribbed tinaco, not a newly scaled cylinder.
 var imported:Node3D=load("res://assets/models/house_model/casa_modelo.glb").instantiate()
 for node in imported.find_children("*","MeshInstance3D",true,false):
  if str(node.name).begins_with("12_"):tank_mesh=node.mesh;break
 imported.free()
 return tank_mesh
