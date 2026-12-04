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
 return {"form":form,"paint":posmod(hash([id,0x98b1]),PAINT.size()),"decay":posmod(hash([id,0x47ab]),4),"trim":posmod(hash([id,0x44d1]),3)}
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
 var doorspan:float=1.35
 var side_span:float=(w-doorspan)*.5
 opening(groups,Basis.IDENTITY,d*.5-.10,0,doorspan,h,Vector2(1.05,2.0),0,wall,trim,wood,iron,wood,0)
 for side in [-1.0,1.0]:
  opening(groups,Basis.IDENTITY,d*.5-.10,side*(doorspan+side_span)*.5,side_span,h,Vector2(minf(.94,side_span-.18),.91),1.02,wall,trim,dark,iron,wood,profile.decay if side<0 else 0)
  var o:=Basis(Vector3.UP,side*PI*.5)
  opening(groups,o,w*.5-.10,0,d,h,Vector2(1.05,.92),1.02,wall,trim,dark,iron,wood,profile.decay if side>0 else 0)
  face(groups,base,o,w*.5+.01,0,.18,d,.36,.05)
  face(groups,trim,o,w*.5+.02,0,h-.13,d,.14,.09)
  face(groups,base,Basis.IDENTITY,d*.5+.01,side*(w+1.05)*.25,.18,(w-1.05)*.5,.36,.05)
 var rear:=Basis(Vector3.UP,PI)
 opening(groups,rear,d*.5-.10,0,w,h,Vector2(1.10,.92),1.02,wall,trim,dark,iron,wood,0)
 face(groups,base,rear,d*.5+.01,0,.18,w,.36,.05)
 face(groups,trim,Basis.IDENTITY,d*.5+.02,0,h-.13,w,.14,.09)
 # Shade canopy differs by roof family; all extensions stay under 0.4 m.
 box(groups,trim,Vector3(0,2.28,d*.5+.13),Vector3(minf(2.5,w*.55),.13,.36))
 for side in [-1.0,1.0]:
  box(groups,iron,Vector3(side*.78,2.13,d*.5+.07),Vector3(.08,.20,.20))
 if form==4:
  box(groups,trim,Vector3(0,h+.10,0),Vector3(w+.16,.20,d+.16))
  for side in [-1.0,1.0]:
   box(groups,wall,Vector3(side*(w*.5-.08),h+.34,0),Vector3(.16,.36,d))
   box(groups,wall,Vector3(0,h+.34,side*(d*.5-.08)),Vector3(w,.36,.16))
  if profile.decay%2==0:
   box(groups,base,Vector3(-w*.28,h+.28,-d*.28),Vector3(.90,.16,.90))
   box(groups,iron,Vector3(-w*.28,h+.68,-d*.28),Vector3(.72,.64,.72))
 else:
  var roof:MeshInstance3D
  var dimensions:=Vector3(w+.24,.95,d+.24)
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
 if profile.decay>=1:
  # Localized exposed masonry at the plinth and a physically raised service pipe.
  for i in range(3):
   box(groups,base,Vector3(w*.5-.38+float(i%2)*.12,.46+float(i)*.075,d*.5+.025),Vector3(.20,.065,.03))
  box(groups,iron,Vector3(w*.5-.19,h*.5,d*.5+.035),Vector3(.055,h-.15,.055))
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
