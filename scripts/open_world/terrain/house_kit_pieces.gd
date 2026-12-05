extends RefCounted
## Metric mesh modules. Immutable source meshes cached by geometry, never by site.
## +Z front, Y up. Modules carry their actual local origin and sockets.
const Finish=preload("res://scripts/open_world/terrain/house_model_finish.gd")
const Photo=preload("res://scripts/open_world/terrain/photographic_surfaces.gd")
const Roofs=preload("res://scripts/open_world/terrain/residential_roofs.gd")
static var meshes:Dictionary={}
static var finishes:Dictionary={}
static var tank_mesh:Mesh
const KitMetal=preload("res://shaders/house_kit_metal.gdshader")
static func zinc_finish(tint:Color)->ShaderMaterial:
 var m:=ShaderMaterial.new();m.shader=KitMetal;m.set_shader_parameter("paint",tint);m.set_shader_parameter("weathering",Photo.architecture_texture("metal","albedo"));return m
const FinishShader=preload("res://shaders/house_kit_finish.gdshader")
static func mineral(role:String,tint:Color,photo:String,normal:String)->ShaderMaterial:
 var m:=ShaderMaterial.new();m.shader=FinishShader
 m.set_shader_parameter("paint",tint);m.set_shader_parameter("photograph",load("res://assets/models/house_model/"+photo+".jpg"));m.set_shader_parameter("detail_normal",load("res://assets/models/house_model/"+normal+".jpg"));m.set_shader_parameter("cement",role=="concrete");return m
static func mat(role:String,paint:String)->Material:
 var key:String=role+":"+paint if role=="wall" else role
 if finishes.has(key):return finishes[key]
 var colors={"cream":Color("#b2a589"),"green":Color("#69816b"),"blue_grey":Color("#849598"),"terracotta":Color("#a88c78"),"cement":Color("#92948a")}
 var m:Material
 match role:
  "wall":m=mineral(role,colors[paint],"wall","wall_normal")
  "trim":m=mineral(role,Color("#a9a28e"),"cream","wall_normal")
  "plinth":m=mineral(role,Color("#777a68"),"plinth","wall_normal")
  "concrete":m=mineral(role,Color("#858175"),"concrete","concrete_normal")
  "zinc":m=zinc_finish(Color("#93978a"))
  "rust":m=zinc_finish(Color("#898c87"))
  "iron":m=Photo.architecture("metal",Color("#62675d"),.45)
  "wood":m=Photo.architecture("wood_planks",Color("#8c7960"),.85)
  "brick":m=Photo.architecture("brick",Color("#96785d"),.65)
  "soil":m=Photo.architecture("concrete",Color("#6f6953"),.65)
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
# Real 45-degree chamfers on milled frames, shutters and hardware.
# Eight vertices per ring, four rings, 60 triangles; no coplanar tessellation.
static func bevel(g:Dictionary,role:String,at:Vector3,size:Vector3,b:float=.012,basis:Basis=Basis.IDENTITY)->void:
 var half:Vector3=size*.5
 b=minf(b,minf(half.x,minf(half.y,half.z))*.38)
 if b<.0005:return
 var st:=batch(g,role)
 var rings:Array=[]
 for layer in range(4):
  var inset:float=b if layer in [0,3] else 0.0
  var y:float=[-half.y,-half.y+b,half.y-b,half.y][layer]
  var x:float=half.x-inset
  var z:float=half.z-inset
  var corner:float=b*.5 if layer in [0,3] else b
  var ring:Array=[]
  for p in [Vector2(-x+corner,-z),Vector2(x-corner,-z),Vector2(x,-z+corner),Vector2(x,z-corner),Vector2(x-corner,z),Vector2(-x+corner,z),Vector2(-x,z-corner),Vector2(-x,-z+corner)]:
   ring.append(at+basis*Vector3(p.x,y,p.y))
  rings.append(ring)
 for layer in range(3):
  for j in range(8):
   var a:Vector3=rings[layer][j];var c:Vector3=rings[layer][(j+1)%8];var d:Vector3=rings[layer+1][(j+1)%8];var e:Vector3=rings[layer+1][j]
   var n:Vector3=(d-a).cross(c-a).normalized()
   if n.dot((a+c+d+e)*.25-at)<0:n=-n
   quad(st,a,c,d,e,n)
 for j in range(1,7):
  tri(st,rings[0][0],rings[0][j],rings[0][j+1],basis*Vector3.DOWN)
  tri(st,rings[3][0],rings[3][j],rings[3][j+1],basis*Vector3.UP)
static func pin(g:Dictionary,role:String,a:Vector3,b:Vector3,r:float,sides:int=8)->void:
 var axis:Vector3=(b-a).normalized()
 var u:Vector3=axis.cross(Vector3.UP).normalized()
 if u.length_squared()<.01:u=axis.cross(Vector3.RIGHT).normalized()
 var v:Vector3=axis.cross(u).normalized()
 var st:=batch(g,role)
 for j in range(sides):
  var p:Vector3=(u*cos(TAU*j/sides)+v*sin(TAU*j/sides))*r
  var q:Vector3=(u*cos(TAU*(j+1)/sides)+v*sin(TAU*(j+1)/sides))*r
  quad(st,a+p,a+q,b+q,b+p,(p+q).normalized())
  tri(st,a,a+q,a+p,-axis);tri(st,b,b+p,b+q,axis)
static func frame(g:Dictionary,role:String,u:float,y:float,z:float,w:float,h:float,d:float)->void:
 bevel(g,role,Vector3(u,y,z),Vector3(w,h,d))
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
  if lower>.45:
   for row in range(2):
    for j in range(3-row):
     var px:float=u-w*.28+j*.19+row*.08
     face(g,"brick",px,lower-.12-row*.085,.009,.17,.065,.018)
  cursor=right
 face(g,"wall",(cursor+length*.5)*.5,h*.5,-.12,length*.5-cursor,h,.24)
 face(g,"plinth",(cursor+length*.5)*.5,.23,.005,length*.5-cursor,.46,.035)
 return finish(key,g)
static func window(w:float,h:float,kind:String,boarded:bool)->Dictionary:
 var key:Array=["window",w,h,kind,boarded]
 if meshes.has(key):return meshes[key]
 var g:Dictionary={}
 face(g,"glass",0,0,-.17,w-.04,h-.04,.025)
 # Deep separate inner metal/wood frame with a stepped rebate.
 for s in [-1.0,1.0]:
  frame(g,"wood" if kind=="wood" else "iron",s*(w*.5-.035),0,-.075,.065,h-.05,.075)
  frame(g,"wood" if kind=="wood" else "iron",0,s*(h*.5-.035),-.075,w-.07,.065,.075)
 for s in [-1.0,1.0]:
  frame(g,"trim",s*(w*.5+.05),0,.015,.10,h+.20,.14)
  frame(g,"trim",0,s*(h*.5+.05),.015,w+.20,.10,.14)
 frame(g,"concrete",0,-h*.5-.09,.07,w+.28,.12,.28)
 if kind=="wood":
  for s in [-1.0,1.0]:
   frame(g,"wood",s*w*.25,0,-.03,w*.46,h-.05,.08)
   for i in range(5):frame(g,"wood",s*w*.25,-h*.5+.12+i*(h-.24)/4,.025,w*.43,.055,.045)
 else:
  if kind=="aluminium_grille":
   for i in range(6):face(g,"iron",0,-h*.5+.085+float(i)*(h-.17)/5,-.07,w-.12,.047,.07)
  for i in range(6):face(g,"iron",(float(i)/5-.5)*(w-.10),0,.09,.023,h,.031)
  for s in [-1.0,1.0]:face(g,"iron",0,s*h*.27,.09,w,.028,.04)
 # Small hinge plates and exposed screw heads at structural fixing points.
 for s in [-1.0,1.0]:
  for y in [-h*.33,h*.33]:
   frame(g,"iron",s*(w*.5-.07),y,.045,.08,.11,.035)
   pin(g,"iron",Vector3(s*(w*.5-.07),y,.063),Vector3(s*(w*.5-.07),y,.083),.018,8)
 if boarded:
  for i in range(3):
   var tilt:=Basis(Vector3.BACK,[-.06,.035,-.09][i])
   bevel(g,"wood",Vector3(0,-h*.31+i*h*.31,.17),Vector3(w+.12,.14,.045),.008,tilt)
   for s in [-1.0,1.0]:
    var pt:Vector3=Vector3(0,-h*.31+i*h*.31,.17)+tilt*Vector3(s*w*.40,0,.025)
    pin(g,"iron",pt,pt+Vector3.BACK*.009,.012,6)
 return finish(key,g)
static func door(w:float,h:float,kind:String)->Dictionary:
 var key:Array=["door",w,h,kind]
 if meshes.has(key):return meshes[key]
 var g:Dictionary={}
 for s in [-1.0,1.0]:frame(g,"trim",s*(w*.5+.055),h*.5,.02,.11,h,.16)
 frame(g,"trim",0,h+.065,.02,w+.22,.13,.18)
 # Door leaf open inward, outside the clear metric passage. No extra collider.
 bevel(g,"wood" if kind=="wood" else "iron",Vector3(-w*.5-.045,h*.49,-w*.46),Vector3(.07,h*.96,w*.88),.012)
 for y in [.35,h*.55,h*.85]:
  box(g,"iron" if kind=="reinforced" else "wood",Vector3(-w*.5-.09,y,-w*.46),Vector3(.025,.095,w*.76))
 bevel(g,"iron",Vector3(-w*.5-.09,h*.48,-w*.75),Vector3(.065,.035,.085),.006)
 for y in [.28,h-.28]:
  pin(g,"iron",Vector3(-w*.5-.045,y-.065,-.035),Vector3(-w*.5-.045,y+.065,-.035),.022,10)
 return finish(key,g)
# Metric drainage fittings, functional eave edges and fasteners.
static func roof_fixings(g:Dictionary,a:Vector3,b:Vector3,c:Vector3,d:Vector3)->void:
 var count:int=maxi(3,ceili(a.distance_to(b)/.65))
 for i in range(count):
  var u:float=(i+.5)/count
  for t in [.12]:
   var p:Vector3=a.lerp(b,u).lerp(d.lerp(c,u),t)+Vector3.UP*.033
   pin(g,"iron",p,p+Vector3.UP*.018,.017,5)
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
  bevel(g,"concrete",Vector3(-w*.24,h+.26,-d*.26),Vector3(1.30,.12,1.30),.025)
  # Roof drain and overflow: real collars and pipe elbows, inside the footprint.
  var drain:=Vector3(w*.5-.21,h+.21,-d*.5+.24)
  pin(g,"iron",drain,drain+Vector3.UP*.04,.105,16)
  pin(g,"tank",drain+Vector3.UP*.04,drain+Vector3.UP*.06,.065,12)
  for i in range(5):box(g,"iron",drain+Vector3(-.055+i*.027,.065,0),Vector3(.011,.012,.105))
 else:
  var st:=batch(g,"zinc" if kind=="gable_zinc" else "rust")
  var a:=Vector3(-x,h,-z);var b:=Vector3(x,h,-z);var c:=Vector3(x,h,z);var e:=Vector3(-x,h,z)
  if kind=="gable_zinc":
   var r0:=Vector3(0,h+rise,-z);var r1:=Vector3(0,h+rise,z)
   Roofs.panel(st,b,c,r1,r0);Roofs.panel(st,e,a,r0,r1);Roofs.seam(st,r0,r1)
   roof_fixings(g,b,c,r1,r0);roof_fixings(g,e,a,r0,r1)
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
   roof_fixings(g,e,a,high0,high1)
   for s in [-1.0,1.0]:
    var at:float=s*d*.5
    tri(batch(g,"wall"),Vector3(-w*.5,h,at),Vector3(w*.5,h,at),Vector3(w*.5,h+rise,at),Vector3(0,0,s))
    box(g,"trim",Vector3(0,h+rise*.5,s*z),Vector3(Vector2(2*x,rise).length(),.13,.075),Basis(Vector3.BACK,atan2(rise,2*x)))
   box(g,"wall",Vector3(w*.5-.12,h+rise*.5,0),Vector3(.24,rise,d))
   box(g,"trim",Vector3(x,h+rise-.065,0),Vector3(.08,.13,2*z))
  quad(st,a,e,c,b,Vector3.DOWN)
  box(g,"trim",Vector3(-x,h-.06,0),Vector3(.10,.12,2*z))
  if kind=="gable_zinc":box(g,"trim",Vector3(x,h-.06,0),Vector3(.10,.12,2*z))
 # Roof-edge water evacuation, mounted tight against the wall.
 var pipe_x:float=-w*.5+.055
 var pipe_z:float=-d*.5+.19
 pin(g,"iron",Vector3(pipe_x,h+.03,pipe_z),Vector3(pipe_x,.30,pipe_z),.044,12)
 pin(g,"iron",Vector3(pipe_x,.30,pipe_z),Vector3(pipe_x,.20,pipe_z+.19),.044,12)
 for y in [.55,1.40,2.20]:
  bevel(g,"trim",Vector3(pipe_x,y,pipe_z+.02),Vector3(.13,.07,.13),.008)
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
  if kind=="gallery":
   var roof_st:=batch(g,"zinc")
   var lo:float=canopy_y-sin(slope)*depth*.5+.055
   var hi:float=canopy_y+sin(slope)*depth*.5+.055
   var a:=Vector3(-roof_width*.5,lo,depth);var b:=Vector3(roof_width*.5,lo,depth)
   var c:=Vector3(roof_width*.5,hi,0);var d:=Vector3(-roof_width*.5,hi,0)
   Roofs.panel(roof_st,a,b,c,d)
   quad(roof_st,a-Vector3.UP*.045,d-Vector3.UP*.045,c-Vector3.UP*.045,b-Vector3.UP*.045,Vector3.DOWN)
   roof_fixings(g,a,b,c,d)
   for j in range(7):
    var px:float=lerpf(-roof_width*.46,roof_width*.46,float(j)/6.0)
    bevel(g,"wood",Vector3(px,canopy_y-.11,depth*.50),Vector3(.075,.10,depth),.009,tilt)
  else:bevel(g,"concrete",Vector3(0,canopy_y,depth*.5),Vector3(roof_width,.13,depth),.018,tilt)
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
# Replace the open imported tank silhouette with a closed, ribbed domestic cistern.
static func tank_closed()->Dictionary:
 var key:Array=["closed_tinaco"]
 if meshes.has(key):return meshes[key]
 var g:Dictionary={}
 var st:=batch(g,"tank")
 var rings:Array=[]
 for pair in [[0.0,.42],[.07,.48],[.16,.48],[.20,.50],[.25,.48],[.40,.48],[.44,.50],[.49,.48],[.64,.48],[.68,.50],[.73,.48],[.88,.48],[.96,.40],[1.0,.23],[1.04,.23]]:
  var ring:Array=[]
  for i in range(24):ring.append(Vector3(cos(TAU*i/24)*pair[1],pair[0],sin(TAU*i/24)*pair[1]))
  rings.append(ring)
 for j in range(rings.size()-1):
  for i in range(24):
   var a:Vector3=rings[j][i];var b:Vector3=rings[j][(i+1)%24];var c:Vector3=rings[j+1][(i+1)%24];var d:Vector3=rings[j+1][i]
   var n:Vector3=(c-a).cross(b-a).normalized()
   if n.dot(Vector3(a.x,0,a.z))<0:n=-n
   quad(st,a,b,c,d,n)
 for i in range(24):
  tri(st,Vector3(0,1.04,0),rings[-1][i],rings[-1][(i+1)%24],Vector3.UP)
  tri(st,Vector3.ZERO,rings[0][i],rings[0][(i+1)%24],Vector3.DOWN)
 pin(g,"iron",Vector3(.40,.13,0),Vector3(.62,.13,0),.035,10)
 pin(g,"iron",Vector3(.62,.13,0),Vector3(.62,.01,0),.035,10)
 return finish(key,g)
static func tank()->Mesh:
 if tank_mesh!=null:return tank_mesh
 # The approved actual ribbed tinaco, not a newly scaled cylinder.
 var imported:Node3D=load("res://assets/models/house_model/casa_modelo.glb").instantiate()
 for node in imported.find_children("*","MeshInstance3D",true,false):
  if str(node.name).begins_with("12_"):tank_mesh=node.mesh;break
 imported.free()
 return tank_mesh
