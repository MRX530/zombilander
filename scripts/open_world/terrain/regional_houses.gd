extends RefCounted
## Regional houses are generated only on existing residential parcels.
## All boxes are grouped by material; the original navigation envelope is unchanged.
const Roofs=preload("res://scripts/open_world/terrain/residential_roofs.gd")
const Scenery=preload("res://scripts/open_world/terrain/scenery_assets.gd")
const Photo=preload("res://scripts/open_world/terrain/photographic_surfaces.gd")
const FORMS=["clay_gable","zinc_hip","zinc_offset","zinc_cross","concrete_flat","timber_hip"]
const PAINT=["#b5ad93","#8a9e8c","#b39a82","#a4a8aa","#c0b69d","#a99b8c","#9d9f83","#b3a3a0"]
const WEIGHTS={
 "montana":[1,5,2,5,0,1],"cuarentena":[1,2,3,4,4,0],"clinica":[4,4,0,3,2,1],
 "puerto":[1,2,4,4,3,1],"pastos":[5,5,1,0,2,0],"pueblo":[0,1,2,3,4,5],
 "barrio":[4,4,0,1,2,3],"colmados":[4,0,3,1,4,2],"cana":[5,1,5,2,0,3],
 "carretera":[1,2,3,4,4,0],"periferia":[0,1,2,3,4,5],"costa":[5,1,0,2,4,5]}
static var cube:BoxMesh
static var finishes:Dictionary={}
static func describe(lot:Dictionary)->Dictionary:
 var id:String=lot.id
 var zone:String=lot.get("zone_id","pueblo")
 var weights:Array=WEIGHTS.get(zone,WEIGHTS.pueblo)
 var form:int=weights[posmod(hash([id,zone,0x72a1]),weights.size())]
 return {"form":form,"paint":posmod(hash([id,0x98b1]),PAINT.size()),"decay":posmod(hash([id,0x47ab]),4),"trim":posmod(hash([id,0x44d1]),3),"design":posmod(hash([id,0x4b83]),4)}
static func material(key:String,tint:Color,repeat:float=1.8)->Material:
 var id:Array=[key,tint,repeat]
 if not finishes.has(id):
  var m:Material=Photo.architecture(key,tint,repeat)
  if m==null:
   var fallback:=StandardMaterial3D.new()
   fallback.albedo_color=tint
   fallback.roughness=.94
   m=fallback
  finishes[id]=m
 return finishes[id]
static func flat(tint:Color)->Material:
 var id:Array=["flat",tint]
 if not finishes.has(id):
  var m:=StandardMaterial3D.new()
  m.albedo_color=tint
  m.roughness=.94
  finishes[id]=m
 return finishes[id]
static func box(groups:Dictionary,m:Material,at:Vector3,size:Vector3,rotation:Basis=Basis.IDENTITY)->void:
 if minf(size.x,minf(size.y,size.z))<.001:return
 if not groups.has(m):groups[m]=[]
 groups[m].append(Transform3D(rotation.scaled_local(size),at))
static func face(groups:Dictionary,m:Material,orientation:Basis,z:float,x:float,y:float,w:float,h:float,d:float)->void:
 box(groups,m,orientation*Vector3(x,y,z),Vector3(w,h,d),orientation)
static func opening(groups:Dictionary,o:Basis,z:float,x:float,span:float,h:float,extent:Vector2,sill:float,wall:Material,trim:Material,glass:Material,iron:Material,wood:Material,decay:int)->void:
 var wing:float=(span-extent.x)*.5
 for side in [-1.0,1.0]:
  face(groups,wall,o,z,x+side*(extent.x+wing)*.5,h*.5,wing,h,.20)
  face(groups,trim,o,z+.11,x+side*(extent.x*.5+.045),sill+extent.y*.5,.09,extent.y+.14,.11)
 face(groups,wall,o,z,x,sill*.5,extent.x,sill,.20)
 var top:float=h-sill-extent.y
 face(groups,wall,o,z,x,sill+extent.y+top*.5,extent.x,top,.20)
 face(groups,trim,o,z+.11,x,sill+extent.y+.04,extent.x+.18,.08,.14)
 face(groups,trim,o,z+.13,x,maxf(.035,sill-.04),extent.x+.20,.08,.23)
 if sill>.1:
  face(groups,glass,o,z-.075,x,sill+extent.y*.5,extent.x,extent.y,.035)
  for i in range(4):face(groups,iron,o,z+.13,x+extent.x*(float(i)/3.0-.5),sill+extent.y*.5,.028,extent.y,.035)
  face(groups,iron,o,z+.14,x,sill+extent.y*.5,extent.x,.035,.035)
  if decay>=2:
   for i in range(2):face(groups,wood,o,z+.18,x,sill+extent.y*(.28+float(i)*.43),extent.x+.12,.15,.055)
static func flush(parent:Node3D,groups:Dictionary,yaw:Basis)->void:
 if cube==null:cube=BoxMesh.new()
 for m in groups:
  var transforms:Array=groups[m]
  var mm:=MultiMesh.new()
  mm.transform_format=MultiMesh.TRANSFORM_3D
  mm.mesh=cube
  mm.instance_count=transforms.size()
  var cpu:Array[Transform3D]=[]
  for i in range(transforms.size()):
   var t:Transform3D=transforms[i]
   var rotated:=Transform3D(yaw*t.basis,yaw*t.origin)
   mm.set_instance_transform(i,rotated)
   cpu.append(rotated)
  var batch:=MultiMeshInstance3D.new()
  batch.name="RegionalFacadeBatch"
  batch.multimesh=mm
  batch.material_override=m
  batch.set_meta("regional_house_batch",true)
  batch.set_meta("regional_transforms",cpu)
  parent.add_child(batch,true)
static func build(parent:Node3D,lot:Dictionary)->void:
 var shell:=Node3D.new()
 shell.name="RegionalHouseShell"
 parent.add_child(shell)
 var profile:Dictionary=describe(lot)
 var form:int=profile.form
 var direction:Vector2=lot.facing
 var yaw:=Basis(Vector3.UP,atan2(direction.x,direction.y))
 var size:Vector2=lot.footprint
 if absf(direction.x)>.5:size=Vector2(size.y,size.x)
 var w:float=size.x
 var d:float=size.y
 var h:float=lot.height
 var tint:=Color(PAINT[profile.paint])
 var wall:=material("wood_planks" if form==5 else "plaster_worn",tint)
 var trim:=material("plaster_worn",Color(["#b9ad96","#8e9286","#d0c4aa"][profile.trim]))
 var base:=material("brick",Color("#786d5d"))
 var wood:=material("wood_planks",Color("#74614b"))
 var iron:=flat(Color("#484e49"))
 var dark:=flat(Color("#293332"))
 var groups:Dictionary={}
 var design:int=profile.design
 var zinc:=material("metal",Color("#7b837e"),.75)
 var oxide:=material("metal",Color("#786052"),.65)
 var concrete:=material("plaster_worn",Color("#807b6d"),1.1)
 var doorspan:float=1.35
 var side_span:float=(w-doorspan)*.5
 opening(groups,Basis.IDENTITY,d*.5-.10,0,doorspan,h,Vector2(1.05,2.0),0,wall,trim,wood,iron,wood,0)
 for side in [-1.0,1.0]:
  opening(groups,Basis.IDENTITY,d*.5-.10,side*(doorspan+side_span)*.5,side_span,h,Vector2(minf(.94,side_span-.18),.91),1.02,wall,trim,dark,iron,wood,profile.decay if side<0 else 0)
  var o:=Basis(Vector3.UP,side*PI*.5)
  if design in [0,2] and d>=6.0:
   for offset in [-1.0,1.0]:
    opening(groups,o,w*.5-.10,offset*d*.25,d*.5,h,Vector2(1.05,.92),1.02,wall,trim,dark,iron,wood,profile.decay if side*offset>0 else 0)
  else:
   opening(groups,o,w*.5-.10,0,d,h,Vector2(1.30 if design==3 else 1.05,.92),1.02,wall,trim,dark,iron,wood,profile.decay if side>0 else 0)
  # Structural pilasters, service vents and streaked plinth vary by subtype.
  for end in [-1.0,1.0]:
   face(groups,trim,o,w*.5+.02,end*(d*.5-.16),h*.5,.23,h,.12)
  if design in [1,3]:
   face(groups,concrete,o,w*.5+.02,0,.72,d,.09,.045)
  if form==5:
   for n in range(8):
    face(groups,wood,o,w*.5+.015,-d*.5+(float(n)+.5)*d/8.0,2.35,.032,.48,.045)
  face(groups,base,o,w*.5+.01,0,.18,d,.36,.05)
  face(groups,trim,o,w*.5+.02,0,h-.13,d,.14,.09)
  face(groups,base,Basis.IDENTITY,d*.5+.01,side*(w+1.05)*.25,.18,(w-1.05)*.5,.36,.05)
 var rear:=Basis(Vector3.UP,PI)
 if design in [1,3] and w>=5.0:
  for offset in [-1.0,1.0]:
   opening(groups,rear,d*.5-.10,offset*w*.25,w*.5,h,Vector2(.90,.92),1.02,wall,trim,dark,iron,wood,profile.decay if offset<0 else 0)
 else:
  opening(groups,rear,d*.5-.10,0,w,h,Vector2(1.10,.92),1.02,wall,trim,dark,iron,wood,profile.decay)
 face(groups,base,rear,d*.5+.01,0,.18,w,.36,.05)
 face(groups,trim,Basis.IDENTITY,d*.5+.02,0,h-.13,w,.14,.09)
 # Gallery canopy, fascia and brackets are actual volumes, not painted lines.
 # Bound projections to the old parcel clearance and do not block the door.
 var canopy_width:float=w-.32 if design in [0,3] else minf(2.7,w*.60)
 var canopy_y:float=2.48 if design!=2 else 2.27
 var canopy_depth:float=.36
 var canopy_material:Material=zinc if form in [1,2,3,5] else trim
 box(groups,canopy_material,Vector3(0,canopy_y,d*.5+.14),Vector3(canopy_width,.10,canopy_depth),Basis(Vector3.RIGHT,.18))
 box(groups,trim,Vector3(0,canopy_y-.08,d*.5+.30),Vector3(canopy_width,.14,.07))
 for side in [-1.0,1.0]:
  box(groups,iron,Vector3(side*(canopy_width*.5-.14),canopy_y-.17,d*.5+.14),Vector3(.065,.42,.34),Basis(Vector3.RIGHT,-.5))
  box(groups,trim,Vector3(side*(w*.5-.14),h*.5,d*.5+.025),Vector3(.28,h,.15))
 if form==5 or design==3:
  for row in range(3):
   for side in [-1.0,1.0]:
    face(groups,wood,Basis.IDENTITY,d*.5+.05,side*(w+1.35)*.25,.35+row*.23,(w-1.35)*.5,.028,.055)
 # Door step on both sides of the live ramp, narrow enough to stay clear.
 for side in [-1.0,1.0]:
  box(groups,concrete,Vector3(side*.86,.055,d*.5+.11),Vector3(.38,.11,.26))
 if form==4:
  box(groups,trim,Vector3(0,h+.10,0),Vector3(w+.16,.20,d+.16))
  for side in [-1.0,1.0]:
   box(groups,wall,Vector3(side*(w*.5-.08),h+.34,0),Vector3(.16,.36,d))
   box(groups,wall,Vector3(0,h+.34,side*(d*.5-.08)),Vector3(w,.36,.16))
  # Inset roof panels, water stains, raised plumbing and parapet caps.
  for side in [-1.0,1.0]:
   box(groups,trim,Vector3(side*(w*.5-.08),h+.56,0),Vector3(.23,.08,d+.08))
   box(groups,trim,Vector3(0,h+.56,side*(d*.5-.08)),Vector3(w,.08,.23))
  box(groups,concrete,Vector3(w*.20,h+.205,d*.20),Vector3(w*.42,.018,d*.33))
  box(groups,iron,Vector3(w*.30,h+.34,d*.25),Vector3(.065,.30,.065))
  if profile.decay%2==0:
   box(groups,base,Vector3(-w*.28,h+.28,-d*.28),Vector3(.90,.16,.90))
   box(groups,iron,Vector3(-w*.28,h+.68,-d*.28),Vector3(.72,.64,.72))
   box(groups,iron,Vector3(-w*.28,h+1.03,-d*.28),Vector3(.77,.07,.77))
 else:
  var roof:MeshInstance3D
  var rise:float=[1.00,1.18,.83,1.32][design]
  var dimensions:=Vector3(w+.48,rise,d+.48)
  if form==0:
   roof=Scenery.fit("roof",dimensions)
   if roof!=null:
    var bounds:AABB=roof.mesh.get_aabb()
    roof.position.y=h-bounds.position.y*roof.scale.y
  if roof==null:
   roof=Roofs.roof(dimensions,1 if form in [0,1,5] else form)
   roof.position.y=h
  if roof!=null:
   roof.name="RegionalRoof"
   roof.rotation.y=atan2(direction.x,direction.y)
   shell.add_child(roof)
   if form!=0:
    # Darken the original roof surface, keeping the actual rib geometry.
    var weathered:=ShaderMaterial.new()
    weathered.shader=preload("res://shaders/regional_zinc.gdshader")
    weathered.set_shader_parameter("weathering",Photo.architecture_texture("metal","albedo"))
    weathered.set_shader_parameter("tone",Color(["#808a87","#a2a29a","#6b7578","#938479"][design]))
    weathered.set_shader_parameter("decay",.28+float(profile.decay)*.19)
    roof.set_surface_override_material(0,weathered)
   # Real gutters and fascia; do not leave an exposed thin roof edge.
   for side in [-1.0,1.0]:
    box(groups,wood,Vector3(side*(w*.5+.18),h-.055,0),Vector3(.12,.18,d+.48))
    box(groups,zinc,Vector3(side*(w*.5+.23),h-.12,0),Vector3(.12,.13,d+.48))
    box(groups,wood,Vector3(0,h-.055,side*(d*.5+.18)),Vector3(w+.48,.18,.12))
   for index in range(6):
    var x:float=lerpf(-w*.42,w*.42,float(index)/5.0)
    box(groups,wood,Vector3(x,h-.16,d*.5+.12),Vector3(.075,.16,.26))
 if profile.decay>=1:
  # Localized exposed masonry at the plinth and a physically raised service pipe.
  # Irregular stepped masonry loss, exposed seams and a drain pipe.
  for i in range(12):
   var row:int=i/4
   var col:int=i%4
   var x:float=w*.5-.92+float(col)*.15+float(row%2)*.04
   if row==2 and col>1:continue
   box(groups,base,Vector3(x,.40+float(row)*.075,d*.5+.027),Vector3(.14,.062,.05))
  box(groups,oxide,Vector3(w*.5-.19,h*.5,d*.5+.06),Vector3(.065,h-.15,.065))
  box(groups,oxide,Vector3(w*.5-.19,.12,d*.5+.14),Vector3(.065,.065,.18))
  for side in [-1.0,1.0]:
   var o:=Basis(Vector3.UP,side*PI*.5)
   for row in range(4):
    face(groups,concrete,o,w*.5+.018,-d*.36+float(row%2)*.10,.18+float(row)*.11,.42-float(row)*.055,.14,.027)
  if profile.decay>=2:
   for row in range(3):
    face(groups,oxide,Basis.IDENTITY,d*.5+.028,-w*.40+float(row)*.08,h-.26-float(row)*.18,.055,.28,.026)
 flush(shell,groups,yaw)
 var leaf:=MeshInstance3D.new()
 leaf.name="RegionalDoorLeaf"
 var leaf_mesh:=BoxMesh.new()
 leaf_mesh.size=Vector3(1.05,2.0,.12)
 leaf.mesh=leaf_mesh
 leaf.material_override=wood
 leaf.transform=Transform3D(yaw,yaw*Vector3(0,1.0,d*.5-.12))
 shell.add_child(leaf)
 parent.set_meta("regional_house_profile",profile)
 parent.set_meta("regional_house_batches",groups.size())
