extends RefCounted
## Regional houses are generated only on existing residential parcels.
## All boxes are grouped by material; the original navigation envelope is unchanged.
const Roofs=preload("res://scripts/open_world/terrain/residential_roofs.gd")
const Scenery=preload("res://scripts/open_world/terrain/scenery_assets.gd")
const Photo=preload("res://scripts/open_world/terrain/photographic_surfaces.gd")
const ZincKit=preload("res://scripts/open_world/terrain/regional_zinc_kit.gd")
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
static func cladding_panel(groups:Dictionary,o:Basis,z:float,x:float,y:float,w:float,h:float,wall:Material,rib:Material)->void:
 face(groups,wall,o,z,x,y,w,h,.20)
 if rib==null or w<.10 or h<.12:return
 # Ribs stop at the actual window or door edge. Never cross an opening.
 var count:int=maxi(1,ceili(w/.24))
 for i in range(count):
  face(groups,rib,o,z+.105,x-w*.5+(float(i)+.5)*w/float(count),y,.035,h-.025,.046)

static func opening(groups:Dictionary,o:Basis,z:float,x:float,span:float,h:float,extent:Vector2,sill:float,wall:Material,trim:Material,glass:Material,iron:Material,wood:Material,decay:int,rib:Material=null)->void:
 var wing:float=(span-extent.x)*.5
 for side in [-1.0,1.0]:
  cladding_panel(groups,o,z,x+side*(extent.x+wing)*.5,h*.5,wing,h,wall,rib)
  face(groups,trim,o,z+.11,x+side*(extent.x*.5+.045),sill+extent.y*.5,.09,extent.y+.14,.11)
 cladding_panel(groups,o,z,x,sill*.5,extent.x,sill,wall,rib)
 var top:float=h-sill-extent.y
 cladding_panel(groups,o,z,x,sill+extent.y+top*.5,extent.x,top,wall,rib)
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
 var is_upper:bool=lot.get("regional_upper",false)
 var h:float=3.10 if is_upper else float(lot.height)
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
 var is_zinc:bool=form in [1,2,3,5] and not is_upper
 if is_upper:
  wall=material("plaster_worn",tint)
 var front_rib:Material=null
 var side_rib:Material=null
 var side_wall:Material=wall
 if is_zinc:
  # Four structural zinc subtypes rather than only roof recolors.
  # The opening dimensions and usable interior footprint stay unchanged.
  match design:
   0:
    wall=zinc;side_wall=zinc;front_rib=zinc;side_rib=zinc
   1:
    pass # masonry under a hipped sheet roof
   2:
    side_wall=zinc;side_rib=zinc # mixed masonry/chapa extension
   3:
    wall=wood;side_wall=wood # timber with cross-gable
  parent.set_meta("regional_zinc_subtype",ZincKit.NAMES[design])
 # Masonry recipes use distinct architectural trim rather than paint alone.
 if not is_zinc and not is_upper:
  for side in [-1.0,1.0]:
   var o:=Basis(Vector3.UP,side*PI*.5)
   if design==0:
    for y in [.48,.61]:face(groups,trim,o,w*.5+.025,0,y,d,.055,.075)
   elif design==1:
    for end in [-1.0,1.0]:
     for y in [.65,1.35,2.05]:
      face(groups,base,o,w*.5+.035,end*(d*.5-.20),y,.34,.12,.08)
   elif design==2:
    for i in range(5):
     face(groups,trim,o,w*.5+.025,-d*.38+float(i)*d*.19,h-.36,.15,.23,.09)
   else:
    for end in [-1.0,1.0]:
     face(groups,concrete,o,w*.5+.045,end*(d*.5-.28),.38,.42,.76,.12)
 var doorspan:float=1.35
 var side_span:float=(w-doorspan)*.5
 opening(groups,Basis.IDENTITY,d*.5-.10,0,doorspan,h,Vector2(1.05,2.0),0,wall,trim,wood,iron,wood,0,front_rib)
 for side in [-1.0,1.0]:
  opening(groups,Basis.IDENTITY,d*.5-.10,side*(doorspan+side_span)*.5,side_span,h,Vector2(minf(.94,side_span-.18),.91),1.02,wall,trim,dark,iron,wood,profile.decay if side<0 else 0,front_rib)
  var o:=Basis(Vector3.UP,side*PI*.5)
  if design in [0,2] and d>=6.0:
   for offset in [-1.0,1.0]:
    opening(groups,o,w*.5-.10,offset*d*.25,d*.5,h,Vector2(1.05,.92),1.02,side_wall,trim,dark,iron,wood,profile.decay if side*offset>0 else 0,side_rib)
  else:
   opening(groups,o,w*.5-.10,0,d,h,Vector2(1.30 if design==3 else 1.05,.92),1.02,side_wall,trim,dark,iron,wood,profile.decay if side>0 else 0,side_rib)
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
   opening(groups,rear,d*.5-.10,offset*w*.25,w*.5,h,Vector2(.90,.92),1.02,side_wall,trim,dark,iron,wood,profile.decay if offset<0 else 0,side_rib)
 else:
  opening(groups,rear,d*.5-.10,0,w,h,Vector2(1.10,.92),1.02,side_wall,trim,dark,iron,wood,profile.decay,side_rib)
 face(groups,base,rear,d*.5+.01,0,.18,w,.36,.05)
 face(groups,trim,Basis.IDENTITY,d*.5+.02,0,h-.13,w,.14,.09)
 # Gallery canopy, fascia and brackets are actual volumes, not painted lines.
 # Bound projections to the old parcel clearance and do not block the door.
 var canopy_width:float=w-.32 if design in [0,3] else minf(2.7,w*.60)
 var canopy_y:float=2.48 if design!=2 else 2.27
 var canopy_depth:float=float(lot.get("gallery_depth",.36)) if design in [0,3] else .36
 var canopy_material:Material=zinc if form in [1,2,3,5] else trim
 var tilt:float=.11 if is_zinc else .0
 var outer_y:float=canopy_y-sin(tilt)*canopy_depth*.5
 box(groups,canopy_material,Vector3(0,canopy_y,d*.5+canopy_depth*.5-.04),Vector3(canopy_width,.10,canopy_depth),Basis(Vector3.RIGHT,tilt))
 box(groups,trim,Vector3(0,outer_y-.08,d*.5+canopy_depth-.06),Vector3(canopy_width,.14,.07))
 for side in [-1.0,1.0]:
  box(groups,iron,Vector3(side*(canopy_width*.5-.14),canopy_y-.21,d*.5+canopy_depth*.27),Vector3(.075,.42,canopy_depth*.68),Basis(Vector3.RIGHT,-.5))
  if canopy_depth>.8:
   # Triangulated cantilever braces, anchored to the wall; no posts in paths.
   var brace_run:float=canopy_depth*.82
   var brace_rise:float=.48
   box(groups,iron,Vector3(side*(canopy_width*.5-.20),canopy_y-.32,d*.5+brace_run*.5),Vector3(.085,.085,Vector2(brace_run,brace_rise).length()),Basis(Vector3.RIGHT,-atan2(brace_rise,brace_run)))
  box(groups,trim,Vector3(side*(w*.5-.14),h*.5,d*.5+.025),Vector3(.28,h,.15))
 if form==5 or design==3:
  for row in range(3):
   for side in [-1.0,1.0]:
    face(groups,wood,Basis.IDENTITY,d*.5+.05,side*(w+1.35)*.25,.35+row*.23,(w-1.35)*.5,.028,.055)
 # Door step on both sides of the live ramp, narrow enough to stay clear.
 for side in [-1.0,1.0]:
  box(groups,concrete,Vector3(side*.86,.055,d*.5+.11),Vector3(.38,.11,.26))
 if is_upper:
  # Ground-to-upper band is above the live entry and below the upper windows.
  box(groups,trim,Vector3(0,h-.075,0),Vector3(w+.16,.15,d+.16))
  # Band stays on the exterior; the actual stair opening is built by the room.
  build_urban_upper(shell,lot,yaw,w,d,wall,trim,wood,iron,dark,concrete)
 elif form==4:
  box(groups,trim,Vector3(0,h+.10,0),Vector3(w+.16,.20,d+.16))
  for side in [-1.0,1.0]:
   box(groups,wall,Vector3(side*(w*.5-.08),h+.34,0),Vector3(.16,.36,d))
   box(groups,wall,Vector3(0,h+.34,side*(d*.5-.08)),Vector3(w,.36,.16))
  # Inset roof panels, water stains, raised plumbing and parapet caps.
  for side in [-1.0,1.0]:
   box(groups,trim,Vector3(side*(w*.5-.08),h+.56,0),Vector3(.23,.08,d+.08))
   box(groups,trim,Vector3(0,h+.56,side*(d*.5-.08)),Vector3(w,.08,.23))
  # Different parapet rhythms and utility details, no new occupied floor.
  if design==1:
   for side in [-1.0,1.0]:
    for i in range(5):
     box(groups,trim,Vector3(-w*.40+float(i)*w*.20,h+.42,side*(d*.5-.08)),Vector3(.20,.25,.20))
  elif design==2:
   box(groups,concrete,Vector3(-w*.25,h+.30,0),Vector3(.60,.20,d*.60))
   for i in range(4):
    box(groups,iron,Vector3(-w*.25,h+.43,-d*.24+float(i)*d*.16),Vector3(.12,.08,.12))
  elif design==3:
   for side in [-1.0,1.0]:
    box(groups,base,Vector3(side*(w*.5-.08),h+.37,0),Vector3(.18,.14,d-.30))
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
   if is_zinc:
    roof=ZincKit.roof(dimensions,design,profile.decay)
   else:
    roof=Roofs.roof(dimensions,1)
   roof.position.y=h
  if roof!=null:
   roof.name="RegionalRoof"
   roof.rotation.y=atan2(direction.x,direction.y)
   shell.add_child(roof)
   if is_zinc:
    roof.set_surface_override_material(0,ZincKit.finish(design,profile.decay))
   # Real gutters and fascia; do not leave an exposed thin roof edge.
   for side in [-1.0,1.0]:
    if is_zinc and design==0:
     # The high edge is at the back. Raked fascia follows the shed slope.
     var rake:float=atan2(rise,d+.48)
     box(groups,wood,Vector3(side*(w*.5+.18),h+rise*.5-.055,0),Vector3(.12,.18,Vector2(d+.48,rise).length()),Basis(Vector3.RIGHT,rake))
     box(groups,wood,Vector3(0,h+(rise if side<0 else 0.0)-.055,side*(d*.5+.18)),Vector3(w+.48,.18,.12))
    else:
     box(groups,wood,Vector3(side*(w*.5+.18),h-.055,0),Vector3(.12,.18,d+.48))
     box(groups,zinc,Vector3(side*(w*.5+.23),h-.12,0),Vector3(.12,.13,d+.48))
     box(groups,wood,Vector3(0,h-.055,side*(d*.5+.18)),Vector3(w+.48,.18,.12))
   if is_zinc and design==0:
    box(groups,zinc,Vector3(0,h-.10,d*.5+.24),Vector3(w+.48,.13,.12))
   # End caps and overlaps on the canopy, with fasteners batched as geometry.
   if is_zinc:
    for i in range(maxi(2,ceili(canopy_width/.28))):
     var x:float=-canopy_width*.5+(float(i)+.5)*canopy_width/float(maxi(2,ceili(canopy_width/.28)))
     box(groups,zinc,Vector3(x,canopy_y+.06,d*.5+canopy_depth*.5-.04),Vector3(.035,.035,canopy_depth),Basis(Vector3.RIGHT,tilt))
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
 parent.set_meta("regional_gallery_depth",canopy_depth)
 parent.set_meta("regional_house_profile",profile)
 parent.set_meta("regional_house_batches",groups.size())

## Three urban upper-storey roof/facade schemes, all using one metric layout.
## Geometry is in canonical entrance space before the normal lot orientation.
static func build_urban_upper(shell:Node3D,lot:Dictionary,yaw:Basis,w:float,d:float,wall:Material,trim:Material,wood:Material,iron:Material,dark:Material,concrete:Material)->void:
 var upper:=Node3D.new()
 upper.name="RegionalUpperShell"
 shell.add_child(upper)
 var variant:int=lot.get("urban_design",0)
 var height:float=2.82
 var rise:float=3.10
 var groups:Dictionary={}
 var upper_wall:=material("plaster_worn",Color(PAINT[describe(lot).paint]).lightened(.08 if variant==0 else .02))
 var half_span:float=w*.5
 var width:float=minf(1.30,half_span-.45)
 for side in [-1.0,1.0]:
  opening(groups,Basis.IDENTITY,d*.5-.10,side*w*.25,half_span,height,Vector2(width,1.10),.92,upper_wall,trim,dark,iron,wood,0)
  var o:=Basis(Vector3.UP,side*PI*.5)
  for offset in [-1.0,1.0]:
   opening(groups,o,w*.5-.10,offset*d*.25,d*.5,height,Vector2(1.13,1.02),1.00,upper_wall,trim,dark,iron,wood,1 if side==offset else 0)
  face(groups,trim,o,w*.5+.015,0,.18,d,.16,.08)
  face(groups,trim,o,w*.5+.025,0,height-.12,d,.18,.10)
  for end in [-1.0,1.0]:
   face(groups,trim,o,w*.5+.015,end*(d*.5-.15),height*.5,.22,height,.12)
 var rear:=Basis(Vector3.UP,PI)
 for side in [-1.0,1.0]:
  opening(groups,rear,d*.5-.10,side*w*.25,half_span,height,Vector2(1.05,1.0),1.00,upper_wall,trim,dark,iron,wood,0)
 # Window grilles with actual projecting masonry shades; no fake balcony door.
 for side in [-1.0,1.0]:
  var x:float=side*w*.25
  box(groups,concrete,Vector3(x,2.18,d*.5+.15),Vector3(width+.46,.12,.42))
  if variant==1:
   box(groups,trim,Vector3(x,.75,d*.5+.11),Vector3(width+.36,.16,.30))
   for i in range(7):
    box(groups,iron,Vector3(x+(float(i)/6.0-.5)*(width+.16),1.07,d*.5+.24),Vector3(.026,.52,.035))
   box(groups,iron,Vector3(x,1.34,d*.5+.24),Vector3(width+.20,.035,.055))
  elif variant==2:
   for n in range(5):
    box(groups,wood,Vector3(x-.55+float(n)*.055,1.46,d*.5+.17),Vector3(.045,1.05,.10))
 box(groups,trim,Vector3(0,.08,d*.5+.04),Vector3(w,.16,.12))
 # roof structure
 if variant==2:
  var roof:=Scenery.fit("roof",Vector3(w+.46,1.25,d+.46))
  if roof!=null:
   var bounds:AABB=roof.mesh.get_aabb()
   roof.position.y=rise+height-bounds.position.y*roof.scale.y
  else:
   roof=Roofs.roof(Vector3(w+.46,1.25,d+.46),1)
   roof.position.y=rise+height
  roof.rotation.y=atan2(lot.facing.x,lot.facing.y)
  roof.name="UrbanPitchedRoof"
  upper.add_child(roof)
 else:
  box(groups,concrete,Vector3(0,height+.10,0),Vector3(w+.25,.20,d+.25))
  for side in [-1.0,1.0]:
   box(groups,upper_wall,Vector3(side*(w*.5-.08),height+.38,0),Vector3(.16,.40,d))
   box(groups,upper_wall,Vector3(0,height+.38,side*(d*.5-.08)),Vector3(w,.40,.16))
   box(groups,trim,Vector3(side*(w*.5-.08),height+.60,0),Vector3(.23,.07,d+.10))
   box(groups,trim,Vector3(0,height+.60,side*(d*.5-.08)),Vector3(w,.07,.23))
  # Realistic rooftop utility bulkhead, not an extra habitable storey.
  if variant==1:
   box(groups,upper_wall,Vector3(-w*.24,height+.55,-d*.25),Vector3(1.50,.72,1.40))
   box(groups,trim,Vector3(-w*.24,height+.95,-d*.25),Vector3(1.66,.12,1.55))
  box(groups,concrete,Vector3(w*.24,height+.29,-d*.25),Vector3(.85,.18,.85))
  box(groups,iron,Vector3(w*.24,height+.70,-d*.25),Vector3(.73,.64,.73))
 # Move all boxes to their upper-storey elevation while preserving local CPU
 # transforms used by the real interior cutaway.
 for m in groups:
  var transforms:Array=groups[m]
  for i in range(transforms.size()):
   var t:Transform3D=transforms[i]
   t.origin.y+=rise
   transforms[i]=t
 flush(upper,groups,yaw)
 shell.set_meta("regional_urban_variant",variant)
