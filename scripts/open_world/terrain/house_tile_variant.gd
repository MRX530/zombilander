extends "res://scripts/open_world/terrain/house_model_decay.gd"
## Authored 6x8 clay-hip dwelling. Only the selected lot; R15 unchanged.
const SITE="building:-1:0:0"
const Finish=preload("res://scripts/open_world/terrain/house_model_finish.gd")
const RealProps=preload("res://scripts/open_world/terrain/realistic_assets.gd")
const BaseModel=preload("res://scripts/open_world/terrain/house_model.gd")
static var enabled:bool=true
var roof_triangles:int=0
var missing_tiles:int=0
var cap_segments:int=0
var porch:MeshInstance3D
var porch_opaque:ShaderMaterial
var porch_clear:ShaderMaterial

static func replace_tile(home:Node3D,record:Dictionary,height_field) -> bool:
 var model:Node3D=begin_tile(home,record,height_field)
 if model==null:return false
 while not model.construct_step():pass
 return true

static func begin_tile(home:Node3D,record:Dictionary,height_field) -> Node3D:
 if not enabled or height_field.world_seed!=194 or record.id!=SITE or home.dimensions!=Vector3(6,3.6,8):return null
 if home.has_node("CasaTejas"):return home.get_node("CasaTejas")
 for child in home.get_children():
  if not child is Node3D or child is CollisionObject3D:continue
  if child is MeshInstance3D and child.position.y<0.0:
   child.material_override=Finish.material("tile_foundation","plinth","wall_normal",Color("#a59c84"),4.0)
   continue
  child.hide()
 home.set_meta("authored_house_model",true)
 home.set_meta("authored_tile_model",true)
 var model:Node3D=load("res://scripts/open_world/terrain/house_tile_variant.gd").new()
 model.name="CasaTejas";home.add_child(model)
 model.begin_construct(home,record,height_field)
 return model

var construct_phase:int=0
func begin_construct(home:Node3D,record:Dictionary,height_field)->void:
 house=home;lot=record;field=height_field;ground_at=BaseModel.ground;register_solid=BaseModel.register_solid
 rng.seed=194490

func construct(home:Node3D,record:Dictionary,height_field) -> void:
 begin_construct(home,record,height_field)
 while not construct_step():pass

func construct_step()->bool:
 # Preserve the original geometry/RNG order; yield only between complete jobs.
 if construct_phase<5:
  build_walls(construct_phase)
 elif construct_phase<10:
  build_roof(construct_phase-5)
 else:
  match construct_phase:
   10: build_yard_court()
   11: build_yard_growth()
   12: build_yard_fixtures()
   13: build_yard_domestic()
   14: build_yard_terrace()
   15: build_yard_bench()
   16: build_yard_perimeter()
   17: build_yard_vine()
   18: finish_batches()
   19: finish_construct()
   _: return true
 construct_phase+=1
 return construct_phase>=20

func finish_construct()->void:
 porch=get_node("EntryCanopy")
 porch_opaque=porch.mesh.surface_get_material(0)
 porch_clear=porch_opaque.duplicate() as ShaderMaterial
 var fade_shader:=Shader.new()
 fade_shader.code=porch_opaque.shader.code.replace("ALBEDO=base;","ALBEDO=base; ALPHA=.22;")
 porch_clear.shader=fade_shader
 set_meta("roof_triangles",roof_triangles);set_meta("missing_tiles",missing_tiles);set_meta("hip_caps",cap_segments)

func tile_material(key:String,tint:Color,style:float,source:String) -> ShaderMaterial:
 if materials.has(key):return materials[key]
 var mat:=ShaderMaterial.new();mat.shader=preload("res://shaders/house_tile_material.gdshader")
 mat.set_shader_parameter("tint",tint);mat.set_shader_parameter("style",style);mat.set_shader_parameter("photo",load(source));materials[key]=mat
 if style>=.5 and style<1.5:
  mat.set_shader_parameter("facade_unique",preload("res://assets/models/house_tile_variant/facade_unique.jpg"))
  mat.set_shader_parameter("facade_relief",preload("res://assets/models/house_tile_variant/facade_relief.png"))
 if style<.5:
  mat.set_shader_parameter("clay_scan",preload("res://assets/models/house_tile_variant/clay_diff.jpg"))
  mat.set_shader_parameter("clay_arm",preload("res://assets/models/house_tile_variant/clay_arm.jpg"))
  mat.set_shader_parameter("clay_normal",preload("res://assets/models/house_tile_variant/clay_nor_gl.jpg"))
 return mat

func plaster() -> Material:
 return tile_material("sand",Color("#bcae94"),1.0,"res://assets/models/house_model/wall_warm.jpg")

func face_wall(side:int,u:float,y:float,w:float,h:float,depth:float,material:SurfaceTool,tint:Color,offset:float=0.0) -> void:
 if w<=.001 or h<=.001:return
 if side==0 or side==1:
  var s:float=1.0 if side==0 else -1.0
  block(material,Vector3(u,y,s*(4.0+offset-depth*.5)),Vector3(w,h,depth),tint)
 else:
  var s:float=1.0 if side==2 else -1.0
  block(material,Vector3(s*(3.0+offset-depth*.5),y,u),Vector3(depth,h,w),tint)

# A true shallow masonry recess, surrounded by irregular plaster fractures.
# The original collider remains continuous behind the decorative brickwork.
func damaged_side_panel(walls:SurfaceTool,brick:SurfaceTool,lo:float,hi:float) -> void:
 var zl:float=-.66;var zh:float=.70;var yl:float=.48;var yh:float=1.35
 face_wall(2,(lo+zl)*.5,1.314,zl-lo,2.628,.24,walls,Color.WHITE)
 face_wall(2,(zh+hi)*.5,1.314,hi-zh,2.628,.24,walls,Color.WHITE)
 face_wall(2,(zl+zh)*.5,yl*.5,zh-zl,yl,.24,walls,Color.WHITE)
 face_wall(2,(zl+zh)*.5,(yh+2.628)*.5,zh-zl,2.628-yh,.24,walls,Color.WHITE)
 var backing:=batch("MasonryBacking",tile_material("exposed_mortar",Color("#b5a28b"),3.0,"res://assets/models/house_model/concrete.jpg"))
 face_wall(2,(zl+zh)*.5,(yl+yh)*.5,zh-zl,yh-yl,.18,backing,Color.WHITE)
 for row in range(6):
  for col in range(7):
   var z:float=zl+.10+col*.20+float(row%2)*.045
   var w:float=minf(.185,zh-z+.07)
   if z>zh or w<.04:continue
   face_wall(2,z,yl+.075+row*.132,w,.115,.030,brick,Color.WHITE*(.83+.22*rng.randf()),-.023)
 var outer:Array[Vector2]=[Vector2(zl,yl),Vector2(-.20,yl),Vector2(.24,yl),Vector2(zh,yl),Vector2(zh,.90),Vector2(zh,yh),Vector2(.22,yh),Vector2(-.25,yh),Vector2(zl,yh),Vector2(zl,.90)]
 var inner:Array[Vector2]=[Vector2(-.47,.66),Vector2(-.15,.61),Vector2(.20,.73),Vector2(.51,.69),Vector2(.43,.90),Vector2(.50,1.11),Vector2(.15,1.15),Vector2(-.23,1.25),Vector2(-.44,1.08),Vector2(-.52,.87)]
 for i in range(outer.size()):
  var j:int=(i+1)%outer.size()
  var a:=Vector3(3.0,outer[i].y,outer[i].x);var b:=Vector3(3.0,outer[j].y,outer[j].x)
  var c:=Vector3(3.0,inner[j].y,inner[j].x);var d:=Vector3(3.0,inner[i].y,inner[i].x)
  quad(walls,a,b,c,d,Vector3.RIGHT,Color.WHITE)
  var n:Vector3=(d-c).cross(Vector3.LEFT).normalized()
  quad(walls,d,c,c-Vector3.RIGHT*.045,d-Vector3.RIGHT*.045,n,Color.WHITE)

# Small lower facade spall underneath the left window. The outer plaster
# is genuinely absent, and the exposed brick and mortar are behind it.
func front_sill_spall(walls:SurfaceTool,center:float,width:float,height:float) -> void:
 var lo:float=center-width*.5;var hi:float=center+width*.5
 var xl:float=center-.43;var xh:float=center+.39;var yl:float=.44;var yh:float=.94
 for segment in [[lo,xl,0.0,height],[xh,hi,0.0,height],[xl,xh,0.0,yl],[xl,xh,yh,height]]:
  face_wall(0,(segment[0]+segment[1])*.5,(segment[2]+segment[3])*.5,segment[1]-segment[0],segment[3]-segment[2],.24,walls,Color.WHITE)
 var mortar:=batch("FrontSpallMortar",tile_material("front_spall_mortar",Color("#a69780"),3.0,"res://assets/models/house_model/concrete.jpg"))
 face_wall(0,(xl+xh)*.5,(yl+yh)*.5,xh-xl,yh-yl,.185,mortar,Color.WHITE)
 var clay:=batch("FrontSpallBricks",tile_material("front_spall_bricks",Color("#b48160"),3.0,"res://assets/models/house_model/concrete.jpg"))
 for row in range(4):
  for k in range(4):
   var x0:float=maxf(xl,xl+k*.218-float(row%2)*.108);var x1:float=minf(xh,xl+(k+1)*.218-float(row%2)*.108-.012)
   if x1-x0>.025:face_wall(0,(x0+x1)*.5,yl+.062+row*.124,x1-x0,.109,.036,clay,Color.WHITE*rng.randf_range(.86,1.07),-.021)
 var outer:Array[Vector2]=[Vector2(xl,yl),Vector2(center-.10,yl),Vector2(xh,yl),Vector2(xh,.72),Vector2(xh,yh),Vector2(center+.07,yh),Vector2(xl,yh),Vector2(xl,.71)]
 var inner:Array[Vector2]=[Vector2(center-.30,.57),Vector2(center-.03,.51),Vector2(center+.24,.61),Vector2(center+.31,.74),Vector2(center+.19,.86),Vector2(center-.10,.90),Vector2(center-.35,.79),Vector2(center-.31,.66)]
 for i in range(outer.size()):
  var j:int=(i+1)%outer.size()
  var a:=Vector3(outer[i].x,outer[i].y,4.0);var b:=Vector3(outer[j].x,outer[j].y,4.0)
  var c:=Vector3(inner[j].x,inner[j].y,4.0);var d:=Vector3(inner[i].x,inner[i].y,4.0)
  quad(walls,a,b,c,d,Vector3.BACK,Color.WHITE)
  quad(walls,d,c,c-Vector3.BACK*.040,d-Vector3.BACK*.040,(d-c).cross(Vector3.FORWARD).normalized(),Color.WHITE)

func build_walls(part:int) -> void:
 var walls:=batch("SandStucco",plaster())
 var sill:=batch("LimeTrim",tile_material("tile_lime",Color("#c1b399"),3.0,"res://assets/models/house_model/cream.jpg"))
 var accent:=batch("TerracottaTrim",tile_material("terracotta_trim",Color("#92745a"),3.0,"res://assets/models/house_tile_variant/clay_diff.jpg"))
 var base:=batch("FoundationTrim",tile_material("tile_plinth",Color("#a0957c"),3.0,"res://assets/models/house_model/plinth.jpg"))
 var timber:=batch("Shutters",plain("old_wood",Color("#74634c"),"res://assets/textures/terrain_cc0/wood_planks/albedo.jpg"))
 var bars:=batch("ForgedGrilles",plain("iron",Color("#56594e"),"res://assets/textures/terrain_cc0/metal/albedo.jpg"))
 var glass:=batch("RecessedGlass",plain("dark_glass",Color("#263631")))
 var brick:=batch("SpalledBrick",tile_material("exposed_clay",Color("#b88a69"),3.0,"res://assets/models/house_model/concrete.jpg"))
 for side in range(part,mini(part+1,4)):
  var length:float=6.0 if side<2 else 8.0
  var openings:Array=[[-1.68,1.24,.92,1.53,false],[0.0,.90,2.10,1.05,true],[1.68,1.24,.92,1.53,false]] if side==0 else ([[-1.4,1.05,.72,1.65,false],[1.4,1.05,.72,1.65,false]] if side==1 else [[-2.0,1.3,.84,1.56,false],[1.70,1.25,.84,1.56,false]])
  var cursor:float=-length*.5
  for spec in openings:
   var u:float=spec[0];var w:float=spec[1];var h:float=spec[2];var y:float=spec[3];var door:bool=spec[4]
   var a:float=u-w*.5;var b:float=u+w*.5;var lo:float=y-h*.5;var hi:float=y+h*.5
   if side==2 and cursor<-.75 and cursor> -1.5 and a>.75:
    damaged_side_panel(walls,brick,cursor,a)
   else:face_wall(side,(cursor+a)*.5,1.314,a-cursor,2.628,.24,walls,Color.WHITE)
   if side==0 and u<-.5:front_sill_spall(walls,u,w,lo)
   else:face_wall(side,u,lo*.5,w,lo,.24,walls,Color.WHITE)
   face_wall(side,u,(hi+2.628)*.5,w,2.628-hi,.24,walls,Color.WHITE)
   cursor=b
   if door:
    for s in [-1.0,1.0]:face_wall(side,u+s*(w*.5+.06),h*.5,.12,h,.17,sill,Color.WHITE,.08)
    face_wall(side,u,h+.06,w+.24,.12,.20,sill,Color.WHITE,.07)
    # Door remains inside the original opening; the panel is folded
    # against the reveal, not across the playable entry.
    block(timber,Vector3(-.44,1.035,3.48),Vector3(.075,2.07,.84),Color.WHITE)
    block(sill,Vector3(.43,1.04,3.90),Vector3(.095,2.08,.15),Color.WHITE)
    rod(bars,Vector3(-.38,1.04,3.63),Vector3(-.30,1.04,3.63),.019,Color.WHITE,6)
    continue
   face_wall(side,u,y,w-.05,h-.05,.025,glass,Color.WHITE,-.14)
   # Iron catches and wooden window frames with a deeper recessed glazing.
   for sign_value in [-1.0,1.0]:
    face_wall(side,u+sign_value*(w*.5-.05),y,.055,h-.05,.075,timber,Color.WHITE,-.025)
   for s in [-1.0,1.0]:
    face_wall(side,u+s*(w*.5+.048),y,.096,h+.14,.16,sill,Color.WHITE,.05)
    face_wall(side,u,y+s*(h*.5+.048),w+.18,.096,.16,sill,Color.WHITE,.05)
   face_wall(side,u,lo-.085,w+.28,.12,.27,sill,Color.WHITE,.15)
   if side==0:
    # Profiled mortar lintel creates an actual bevel, not a painted rectangle.
    var trim:=batch("WindowLintelBevel",tile_material("lintel_trim",Color("#b7a68d"),3.0,"res://assets/models/house_model/cream.jpg"))
    var x0:float=u-w*.5-.15;var x1:float=u+w*.5+.15
    var top:float=hi+.174
    quad(trim,Vector3(x0,top,4.024),Vector3(x1,top,4.024),Vector3(x1-.035,top-.042,4.145),Vector3(x0+.035,top-.042,4.145),Vector3(0,.94,.34).normalized(),Color.WHITE)
    face_wall(side,u,lo-.06,w+.29,.045,.28,accent,Color.WHITE,.165)
    face_wall(side,u,hi+.135,w+.31,.075,.24,sill,Color.WHITE,.105)
    face_wall(side,u,lo-.16,w+.20,.063,.19,sill,Color.WHITE,.10)
    for sl in range(7):
     if u>0 and sl in [3,4]:continue
     face_wall(side,u-w*.44+w*.145*sl,y,w*.14,h-.08,.060,timber,Color.WHITE,.006)
    for s in [-1.0,1.0]:face_wall(side,u,y+s*.27,w-.08,.07,.10,timber,Color.WHITE,.038)
    # Shutter hardware and deep split wood at the damaged right-hand window.
    var hardware:=batch("ShutterHardware",plain("shutter_iron",Color("#817766"),"res://assets/textures/terrain_cc0/metal/albedo.jpg"))
    for hinge_y in [y-.30,y+.30]:
     for sign_value in [-1.0,1.0]:
      var hx:float=u+sign_value*(w*.5-.055)
      rod(hardware,Vector3(hx,hinge_y-.052,4.052),Vector3(hx,hinge_y+.052,4.052),.014,Color.WHITE,6)
      block(hardware,Vector3(hx-sign_value*.058,hinge_y,4.046),Vector3(.104,.039,.017),Color.WHITE)
    if u>0:
     var split:=batch("SplinteredShutter",plain("split_wood",Color("#8f7453"),"res://assets/textures/terrain_cc0/wood_planks/albedo.jpg"))
     var front_z:float=4.016
     var chip_a:=Vector3(u-.10,y-.43,front_z);var chip_b:=Vector3(u+.055,y-.43,front_z)
     var chip_c:=Vector3(u+.031,y+.08,front_z+.038);var chip_d:=Vector3(u-.092,y-.05,front_z+.029)
     quad(split,chip_a,chip_b,chip_c,chip_d,Vector3.BACK,Color.WHITE)
     quad(split,chip_a-Vector3.BACK*.035,chip_b-Vector3.BACK*.035,chip_b,chip_a,Vector3.DOWN,Color.WHITE*.77)
     quad(split,chip_d,chip_c,chip_c-Vector3.BACK*.035,chip_d-Vector3.BACK*.035,Vector3.UP,Color.WHITE*.90)
   else:
    for sl in range(4):face_wall(side,u,y-h*.33+float(sl)*h*.22,w-.12,.08,.055,timber,Color.WHITE,-.065)
   for k in range(6):face_wall(side,u-w*.42+float(k)*w*.168,y,.026,h+.01,.032,bars,Color.WHITE,.10)
   for s in [-1.0,1.0]:face_wall(side,u,y+s*h*.26,w+.025,.031,.035,bars,Color.WHITE,.12)
  face_wall(side,(cursor+length*.5)*.5,1.314,length*.5-cursor,2.628,.24,walls,Color.WHITE)
  if side==0:
   for s in [-1.0,1.0]:face_wall(side,s*1.77,.21,2.45,.42,.08,base,Color.WHITE,.035)
  else:face_wall(side,0,.21,length,.42,.08,base,Color.WHITE,.035)
  face_wall(side,0,2.60,length+.06,.12,.15,sill,Color.WHITE,.065)
 if part<4:return
 # Inset masonry repair, at the actual base below a window: separate inset
 # courses and raised fragmented plaster edges with staggered silhouettes.
 # Brick is retained in the true lower sill damage instead of floating
 # rectangular decals; visual damage is otherwise in the stucco material.
 for col in range(3):
  face_wall(2,-2.30+float(col)*.21,1.05,.19,.085,.07,brick,Color.WHITE,.065)
 for side in [-1.0,1.0]:
  block(sill,Vector3(side*2.84,1.30,3.94),Vector3(.19,2.60,.18),Color.WHITE)
 # A low clay lean-to entry, in the same architectural language as the
 # main hip roof. The real geometry is independent for camera cutaway.
 var awning:=batch("EntryCanopy",tile_material("entry_clay",Color("#8d553c"),0.0,"res://assets/models/house_model/concrete.jpg"))
 var wood:=batch("CanopyBrackets",plain("brackets",Color("#8a7558"),"res://assets/textures/terrain_cc0/wood_planks/albedo.jpg"))
 for row in range(3):
  var z0:float=4.03+.245*row;var z1:float=minf(4.80,z0+.263)
  var h0:float=2.53-(z0-4.03)*.39;var h1:float=2.53-(z1-4.03)*.39
  for i in range(8):
   var x0:float=-1.28+i*.32
   var tone:Color=Color.WHITE*(.96+.035*sin(i+row*.5))
   var profile:Array=[.004,.052,.019,.004]
   for j in range(3):
    var xa:float=x0+j*.32/3.0;var xb:float=x0+(j+1)*.32/3.0
    var a:=Vector3(xa,h1+profile[j],z1);var b:=Vector3(xb,h1+profile[j+1],z1)
    var c:=Vector3(xb,h0+profile[j+1]-.015,z0);var d:=Vector3(xa,h0+profile[j]-.015,z0)
    var n:Vector3=(c-a).cross(b-a).normalized()
    if n.y<0:n=-n
    clay_face(awning,a,b,c,d,n,tone,float(j)/3.0,float(j+1)/3.0,posmod(i*7+row*11,16))
    clay_face(awning,a-Vector3.UP*.026,b-Vector3.UP*.026,b,a,Vector3.BACK,tone*.85,float(j)/3.0,float(j+1)/3.0,posmod(i*7+row*11,16))
 awning.generate_tangents()
 # The wood deck is part of the canopy's opacity transition as a separate
 # surface under it; leave only the narrow support rails visible on fade.
 for sign_value in [-1.0,1.0]:
  var xx:float=sign_value*1.12
  rod(wood,Vector3(xx,2.01,4.04),Vector3(xx,2.19,4.76),.046,Color.WHITE,4)
  block(wood,Vector3(xx,2.22,4.07),Vector3(.14,.44,.11),Color.WHITE)
  rod(wood,Vector3(xx,2.16,4.09),Vector3(xx,2.22,4.73),.046,Color.WHITE,4)
 block(wood,Vector3(0,2.18,4.74),Vector3(2.50,.090,.095),Color.WHITE)
 for i in range(6):
  var xx:float=-1.15+i*.46
  rod(wood,Vector3(xx,2.45,4.06),Vector3(xx,2.16,4.78),.027,Color.WHITE,4)
 # Full depth porch: two narrow turned masonry posts support the existing
 # tiled lean-to. They flank, rather than obstruct, the original doorway.
 var columns:=batch("EntryColumns",tile_material("porch_columns",Color("#b9ac91"),3.0,"res://assets/models/house_model/cream.jpg"))
 var feet:=batch("EntryColumnFeet",tile_material("porch_column_feet",Color("#9c8d76"),3.0,"res://assets/models/house_model/concrete.jpg"))
 for sign_value in [-1.0,1.0]:
  var x:float=sign_value*1.11;var z:float=4.63
  var low:float=level(x,z)+.09;var high:float=2.16
  var pos:=Vector3(x,0,z)
  var off:Vector3=house.basis*pos
  var world_center:Vector2=lot.position+Vector2(off.x,off.z)
  var radius:float=.125*(absf(cos(house.rotation.y))+absf(sin(house.rotation.y)))
  var rect:=Rect2(world_center-Vector2.ONE*radius,Vector2.ONE*radius*2.0)
  var safe:bool=true
  for existing in house.get_parent().get_meta("town_solids",[]):
   if rect.grow(.05).intersects(existing):safe=false
  if not safe:continue
  block(feet,Vector3(x,low+.055,z),Vector3(.25,.11,.25),Color.WHITE)
  block(feet,Vector3(x,low+.148,z),Vector3(.19,.076,.19),Color.WHITE)
  var shaft_low:float=low+.186;var shaft_high:float=high-.15
  # Eight-sided shaft with narrow bevels and a modest tapered capital.
  var profile:Array[Vector2]=[Vector2(.085,shaft_low),Vector2(.078,shaft_low+.15),Vector2(.066,shaft_high-.09),Vector2(.086,shaft_high),Vector2(.10,shaft_high+.04)]
  for row in range(profile.size()-1):
   for k in range(8):
    var a0:float=TAU*k/8.0+PI/8.0;var a1:float=TAU*(k+1)/8.0+PI/8.0
    var a:=Vector3(x+cos(a0)*profile[row].x,profile[row].y,z+sin(a0)*profile[row].x)
    var b:=Vector3(x+cos(a1)*profile[row].x,profile[row].y,z+sin(a1)*profile[row].x)
    var c:=Vector3(x+cos(a1)*profile[row+1].x,profile[row+1].y,z+sin(a1)*profile[row+1].x)
    var d:=Vector3(x+cos(a0)*profile[row+1].x,profile[row+1].y,z+sin(a0)*profile[row+1].x)
    quad(columns,a,b,c,d,Vector3(cos((a0+a1)*.5),0,sin((a0+a1)*.5)),Color.WHITE)
  block(columns,Vector3(x,high-.052,z),Vector3(.21,.104,.21),Color.WHITE)
  var body:=StaticBody3D.new();body.name="EntryColumnSolid";body.position=Vector3(x,(low+high)*.5,z);add_child(body,true)
  var shape:=BoxShape3D.new();shape.size=Vector3(.25,high-low,.25)
  var collision:=CollisionShape3D.new();collision.shape=shape;body.add_child(collision)
  register_solid.call(house,lot,pos,Vector2(.25,.25))
 # A compact weathered ceramic doorstep and reveal: fitted to the existing
 # entrance path, no artificial step height or navigation change.
 var threshold:=batch("EntryThreshold",tile_material("threshold",Color("#a99b80"),3.0,"res://assets/models/house_model/concrete.jpg"))
 for i in range(12):
  var x0:float=-1.28+i*.2133;var x1:float=x0+.2133
  var z0:float=4.04;var z1:float=4.71
  quad(threshold,Vector3(x0,level(x0,z0)+.082,z0),Vector3(x1,level(x1,z0)+.082,z0),Vector3(x1,level(x1,z1)+.082,z1),Vector3(x0,level(x0,z1)+.082,z1),Vector3.UP,Color.WHITE)
 # Traditional fired-clay porch landing: individual worn square tiles,
 # restrained border, no added height over the old landing or doorway.
 var landing:=batch("CeramicEntryFloor",tile_material("entry_pavers",Color("#a1886d"),3.0,"res://assets/models/house_tile_variant/clay_diff.jpg"))
 for ix in range(12):
  for iz in range(3):
   var x0:float=-1.277+ix*.212;var x1:float=x0+.201
   var z0:float=4.045+iz*.219;var z1:float=z0+.208
   var tone:Color=Color("#a38467") if ix in [0,11] or iz==2 else Color("#d5c7a7")
   tone*=rng.randf_range(.88,1.06)
   quad(landing,Vector3(x0,level(x0,z0)+.091,z0),Vector3(x1,level(x1,z0)+.091,z0),Vector3(x1,level(x1,z1)+.091,z1),Vector3(x0,level(x0,z1)+.091,z1),Vector3.UP,tone)
 # Thin hand-finished reveal under the eaves and raised sill trim.
 for side in range(4):
  var width:float=5.84 if side<2 else 7.84
  face_wall(side,0,2.53,width,.075,.11,sill,Color.WHITE,.10)
 walls.generate_tangents()

# Each slope has a fixed tile grid, clipped at the true hip line. No stretching
# across a triangular face: boundary tiles terminate at the diagonal ridge.
func roof_point(a:Vector3,b:Vector3,d:Vector3,c:Vector3,t:float,u:float,relief:float) -> Vector3:
 var left:Vector3=a.lerp(d,t);var right:Vector3=b.lerp(c,t)
 var axis:Vector3=(b-a).normalized()
 var min_u:float=(left-a).dot(axis);var max_u:float=(right-a).dot(axis)
 var fraction:float=clampf((u-min_u)/maxf(max_u-min_u,.0001),0,1)
 return left.lerp(right,fraction)+Vector3.UP*relief

func clay_face(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,d:Vector3,n:Vector3,tint:Color,lo:float=0.0,hi:float=1.0,atlas_cell:int=0) -> void:
 var verts:Array[Vector3]=[a,b,c,d]
 var uvs:Array[Vector2]=[Vector2(lo,0),Vector2(hi,0),Vector2(hi,1),Vector2(lo,1)]
 for indices in [[0,1,2],[0,2,3]]:
  if (verts[indices[2]]-verts[indices[0]]).cross(verts[indices[1]]-verts[indices[0]]).dot(n)<0:
   var old:int=indices[1];indices[1]=indices[2];indices[2]=old
  for j in indices:
   st.set_normal(n);st.set_color(tint);st.set_uv(uvs[j])
   var atlas_origin:=Vector2(atlas_cell%4,floori(float(atlas_cell)/4.0))*.25
   st.set_uv2(atlas_origin+Vector2.ONE*(8.5/1024.0)+uvs[j]*(239.0/1024.0))
   st.add_vertex(verts[j])

# Five vertices across the curved clay profile; the cut front face is
# triangulated as one closed lip rather than four duplicated quads.
func clay_triangle(st:SurfaceTool,verts:Array[Vector3],uvs:Array[Vector2],normal:Vector3,tone:Color,sample:int) -> void:
 var order:Array[int]=[0,1,2]
 if (verts[2]-verts[0]).cross(verts[1]-verts[0]).dot(normal)<0:order=[0,2,1]
 var origin:=Vector2(sample%4,floori(float(sample)/4.0))*.25
 for j in order:
  st.set_normal(normal);st.set_color(tone);st.set_uv(uvs[j])
  st.set_uv2(origin+Vector2.ONE*(8.5/1024.0)+uvs[j]*(239.0/1024.0));st.add_vertex(verts[j])

func build_roof(part:int) -> void:
 var tile:=batch("ClayTiles",tile_material("terracotta",Color("#784a32"),0.0,"res://assets/models/house_model/concrete.jpg"))
 var ridge:=batch("HipRidgeCaps",tile_material("ridge_clay",Color("#835038"),0.0,"res://assets/models/house_model/concrete.jpg"))
 var fascia:=batch("RoofFascia",plain("eave_timber",Color("#79654f"),"res://assets/textures/terrain_cc0/wood_planks/albedo.jpg"))
 var gutter:=batch("TerracottaGutter",plain("gutter_rust",Color("#706b5b"),"res://assets/textures/terrain_cc0/metal/albedo.jpg"))
 var wood:=batch("ExposedBattens",plain("roof_wood",Color("#7f6a4d"),"res://assets/textures/terrain_cc0/wood_planks/albedo.jpg"))
 var dark:=batch("RoofDeck",plain("roof_deck",Color("#39352b"),"res://assets/textures/terrain_cc0/wood_planks/albedo.jpg"))
 var eave:float=2.66;var peak:float=3.57
 var a:=Vector3(-3.22,eave,-4.22);var b:=Vector3(3.22,eave,-4.22);var c:=Vector3(3.22,eave,4.22);var d:=Vector3(-3.22,eave,4.22)
 var r0:=Vector3(0,peak,-1.0);var r1:=Vector3(0,peak,1.0)
 var faces:Array=[[a,b,r0,r0],[b,c,r1,r0],[c,d,r1,r1],[d,a,r0,r1]]
 for s in range(part,mini(part+1,4)):
  var f:Array=faces[s];var p:Vector3=f[0];var q:Vector3=f[1];var top_l:Vector3=f[3];var top_r:Vector3=f[2]
  var axis:Vector3=(q-p).normalized();var width:float=p.distance_to(q)
  var rows:int=9;var cols:int=ceili(width/.34);var pitch:float=width/cols
  for row in range(rows):
   var t0:float=float(row)/rows;var t1:float=minf(1.0,float(row+1)/rows+.016)
   var min0:float=(p.lerp(top_l,t0)-p).dot(axis);var max0:float=(q.lerp(top_r,t0)-p).dot(axis)
   for k in range(cols):
    var u0:float=k*pitch;var u1:float=(k+1)*pitch
    if u1<=min0 or u0>=max0:continue
    var missing:bool=s==1 and ((row==1 and k in [13,14]) or (row==2 and k in [12,13,14]) or (row==3 and k in [13,14]) or (row==4 and k==13)) 
    if missing:
     missing_tiles+=1
     # Exposed horizontal battens across the open gap, not a black overlay.
     var x:Vector3=roof_point(p,q,top_l,top_r,t0,u0,-.036);var y:Vector3=roof_point(p,q,top_l,top_r,t0,u1,-.036)
     rod(wood,x,y,.052,Color("#e2c9a5"),4)
     if k in [12,13,14]:
      var rafter0:Vector3=roof_point(p,q,top_l,top_r,t0,u0+.15,-.071)
      var rafter1:Vector3=roof_point(p,q,top_l,top_r,t1,u0+.15,-.071)
      rod(wood,rafter0,rafter1,.036,Color("#ead2a7"),4)
     # One dislodged tile rests diagonally over its surviving batten.
     if row==2 and k==13:
      var loose_sample:int=posmod(k*7+row*11+s*3,16)
      var dx:float=pitch*.14
      for j in range(3):
       var f0:float=u0+pitch*.18+j*pitch*.21;var f1:float=f0+pitch*.21
       var loose_profile:Array=[.026,.078,.038,.026]
       var va:Vector3=roof_point(p,q,top_l,top_r,t0+.015,f0,loose_profile[j]+.06)
       var vb:Vector3=roof_point(p,q,top_l,top_r,t0+.015,f1,loose_profile[j+1]+.06)
       var vc:Vector3=roof_point(p,q,top_l,top_r,t1-.038,f1+dx,loose_profile[j+1]+.008)
       var vd:Vector3=roof_point(p,q,top_l,top_r,t1-.038,f0+dx,loose_profile[j]+.008)
       var n0:Vector3=(vc-va).cross(vb-va).normalized()
       if n0.y<0:n0=-n0
       clay_face(tile,va,vb,vc,vd,n0,Color(.92,.88,.84),float(j)/3,float(j+1)/3,loose_sample);roof_triangles+=2
       clay_face(tile,va-Vector3.UP*.032,vb-Vector3.UP*.032,vb,va,(p-top_l).normalized(),Color(.75,.69,.62),float(j)/3,float(j+1)/3,loose_sample);roof_triangles+=2
     # Retain fractured portions at the outer edges of the damage.
     # Each fragment has a cut lip and sits on its original clay course.
     if (row==1 and k==13) or (row==3 and k==14) or (row==4 and k==13):
      var left_edge:bool=k==13
      var f0:float=u0 if left_edge else u0+pitch*.66
      var f1:float=u0+pitch*.34 if left_edge else u1
      var x0:Vector3=roof_point(p,q,top_l,top_r,t0,f0,.024)
      var x1:Vector3=roof_point(p,q,top_l,top_r,t0,f1,.057)
      var y0:Vector3=roof_point(p,q,top_l,top_r,t1,f0,.014)
      var y1:Vector3=roof_point(p,q,top_l,top_r,t0+(t1-t0)*.57,f1,.026)
      var norm:Vector3=(y1-x0).cross(x1-x0).normalized()
      if norm.y<0:norm=-norm
      clay_face(tile,x0,x1,y1,y0,norm,Color(.91,.88,.83),0.0,.45,posmod(k+row,16));roof_triangles+=2
      clay_face(tile,x0-Vector3.UP*.032,x1-Vector3.UP*.032,x1,x0,(p-top_l).normalized(),Color(.76,.71,.65),0.0,.45,posmod(k+row,16));roof_triangles+=2
     continue
    # Correlated firing batches plus gentle individual colour variation.
    # No checkerboard contrast between neighbouring tiles.
    var cluster:float=.50+.30*sin(k*.47+row*.63+s*1.8)+.15*cos(row*.59-k*.38)
    var tone:Color=Color.WHITE*(.94+.08*clampf(cluster,0.0,1.0))*rng.randf_range(.98,1.02)
    var sample:int=posmod(k*7+row*11+s*3,16)
    var curvature:float=.91+.15*clampf(cluster,0.0,1.0)
    var profile:Array=[.006,.051*curvature,.067*curvature,.023*curvature,.006]
    var edge_points:Array[Vector3]=[]
    for j in range(5):
     var x:float=lerpf(u0,u1,float(j)/4.0)
     edge_points.append(roof_point(p,q,top_l,top_r,t0,x,profile[j]+.018))
    for j in range(4):
     var l:float=lerpf(u0,u1,float(j)/4.0);var r:float=lerpf(u0,u1,float(j+1)/4.0)
     var v0:Vector3=edge_points[j];var v1:Vector3=edge_points[j+1]
     var v2:Vector3=roof_point(p,q,top_l,top_r,t1,r,profile[j+1]-.004);var v3:Vector3=roof_point(p,q,top_l,top_r,t1,l,profile[j]-.004)
     var normal:Vector3=(v2-v0).cross(v1-v0).normalized()
     if normal.y<0:normal=-normal
     if normal.length_squared()<.01:normal=Vector3.UP
     clay_face(tile,v0,v1,v2,v3,normal,tone,float(j)/4.0,float(j+1)/4.0,sample);roof_triangles+=2
    var lower0:Vector3=edge_points[0]-Vector3.UP*.032
    var lower1:Vector3=edge_points[4]-Vector3.UP*.032
    var lip_normal:Vector3=(p-top_l).normalized()
    for j in range(4):
     clay_triangle(tile,[lower0,edge_points[j],edge_points[j+1]],[Vector2(0,.11),Vector2(float(j)/4.0,.02),Vector2(float(j+1)/4.0,.02)],lip_normal,tone*.85,sample);roof_triangles+=1
    clay_triangle(tile,[lower0,edge_points[4],lower1],[Vector2(0,.11),Vector2(1,.02),Vector2(1,.11)],lip_normal,tone*.85,sample);roof_triangles+=1
  # Timber deck visible beneath small broken tiles, lowered from the surface.
  quad(dark,p-Vector3.UP*.21,q-Vector3.UP*.21,top_r-Vector3.UP*.21,top_l-Vector3.UP*.21,Vector3.UP,Color.WHITE)
  rod(wood,p-Vector3.UP*.08,q-Vector3.UP*.08,.065,Color.WHITE,4)
  # Visible fascia and rafters underneath the real projecting eave.
  var out:Vector3=axis.cross(Vector3.UP).normalized()
  if out.dot((p+q)*.5)<0:out=-out
  var face_a:Vector3=p-Vector3.UP*.045;var face_b:Vector3=q-Vector3.UP*.045
  quad(fascia,face_a,face_b,face_b-Vector3.UP*.12,face_a-Vector3.UP*.12,out,Color.WHITE)
  for i in range(1,ceili(width/.54)):
   var at:Vector3=p+axis*float(i)*.54-Vector3.UP*.12
   if at.distance_to(p)>width-.12:continue
   rod(fascia,at-out*.27,at+out*.016,.033,Color.WHITE,4)
  # Open U-profile gutter along the service facade. The trough is not solid.
  if s==1:
   var a0:Vector3=p+out*.048-Vector3.UP*.052;var b0:Vector3=q+out*.048-Vector3.UP*.052
   var profile:Array[Vector2]=[Vector2(-.04,0),Vector2(-.035,-.075),Vector2(.005,-.112),Vector2(.085,-.105),Vector2(.13,-.046),Vector2(.135,.015)]
   for i in range(profile.size()-1):
    var f0:Vector2=profile[i];var f1:Vector2=profile[i+1]
    var v0:Vector3=a0+out*f0.x+Vector3.UP*f0.y;var v1:Vector3=b0+out*f0.x+Vector3.UP*f0.y
    var v2:Vector3=b0+out*f1.x+Vector3.UP*f1.y;var v3:Vector3=a0+out*f1.x+Vector3.UP*f1.y
    quad(gutter,v0,v1,v2,v3,(v2-v0).cross(v1-v0).normalized(),Color.WHITE)
 if part<4:return
 for pair in [[a,r0],[b,r0],[c,r1],[d,r1],[r0,r1]]:
  var start:Vector3=pair[0];var end:Vector3=pair[1];var across:Vector3=(end-start).cross(Vector3.UP).normalized()*.145
  var count:int=ceili(start.distance_to(end)/.36)
  for i in range(count):
   var t0:float=float(i)/count;var t1:float=minf(1.0,float(i+1)/count+.025)
   var x:Vector3=start.lerp(end,t0)+Vector3.UP*.065;var y:Vector3=start.lerp(end,t1)+Vector3.UP*.065
   # Overlapping semi-cylindrical clay ridge tiles, with a raised rounded
   # profile and a visible cut end rather than a flat triangular seam.
   var radial:Vector3=across.normalized()*.153
   var tone:Color=Color(.97,.91,.85)*rng.randf_range(.91,1.02)
   for j in range(8):
    var a0:float=PI*float(j)/8.0;var a1:float=PI*float(j+1)/8.0
    var off0:Vector3=radial*cos(a0)+Vector3.UP*(.091*sin(a0));var off1:Vector3=radial*cos(a1)+Vector3.UP*(.091*sin(a1))
    var v0:Vector3=x+off0;var v1:Vector3=x+off1;var v2:Vector3=y+off1-Vector3.UP*.017;var v3:Vector3=y+off0-Vector3.UP*.017
    var normal:Vector3=(v2-v0).cross(v1-v0).normalized()
    if normal.y<0:normal=-normal
    clay_face(ridge,v0,v1,v2,v3,normal,tone,float(j)/8.0,float(j+1)/8.0,posmod(i*7,16))
    var inner0:Vector3=off0*.81;var inner1:Vector3=off1*.81
    clay_face(ridge,x+inner0,x+inner1,v1,v0,(start-end).normalized(),tone*.72,float(j)/8.0,float(j+1)/8.0,posmod(i*7,16))
   cap_segments+=1
 tile.generate_tangents()
 ridge.generate_tangents()

func boundary_material() -> Material:
 return tile_material("tile_boundary",Color("#a49a85"),3.0,"res://assets/models/house_model/cream.jpg")

# Breezeblock masonry common in Caribbean service yards. Holes are real
# mesh openings above a continuous lower course; collider/nav extent is
# identical to R12. Use fractured ends and dark exposed aggregate.
func tile_boundary(a:Vector2,b:Vector2) -> void:
 var center:Vector2=(a+b)*.5;var width:float=a.distance_to(b)
 var rotated:Vector3=house.basis*Vector3(center.x,0,center.y)
 var at:Vector2=lot.position+Vector2(rotated.x,rotated.z);var yaw:float=house.rotation.y
 var size:=Vector2(.18,width)
 var expanded:=Vector2(absf(cos(yaw))*size.x+absf(sin(yaw))*size.y,absf(sin(yaw))*size.x+absf(cos(yaw))*size.y)
 var rect:=Rect2(at-expanded*.5,expanded)
 for existing in house.get_parent().get_meta("town_solids",[]):
  if rect.grow(.05).intersects(existing):return
 var bottom:float=minf(level(a.x,a.y),level(b.x,b.y))-.04
 var top:float=maxf(level(a.x,a.y),level(b.x,b.y))+.66
 var st:=batch("BoundaryMasonry",boundary_material());var cap:=batch("BoundaryCaps",boundary_material())
 var vents:=batch("PatioBreezeBlocks",tile_material("vent_masonry",Color("#9a8873"),3.0,"res://assets/models/house_model/concrete.jpg"))
 var low_top:float=top-.30
 block(st,Vector3(center.x,(low_top+bottom)*.5,center.y),Vector3(.18,low_top-bottom,width),Color.WHITE)
 var count:int=maxi(3,roundi((width-.34)/.28));var step:float=(width-.34)/count
 for i in range(count):
  var z:float=a.y+.17+(i+.5)*step
  var tint:Color=Color.WHITE*rng.randf_range(.83,1.03)
  block(vents,Vector3(center.x,low_top+.032,z),Vector3(.18,.064,step-.010),tint)
  if i==count-2 and a.y<0:
   broken_stone(vents,Vector3(center.x,low_top+.064,z-step*.24),Vector3(.14,.11,.11),tint)
   continue
  block(vents,Vector3(center.x,low_top+.244,z),Vector3(.18,.065,step-.01),tint)
  for side in [-1.0,1.0]:
   block(vents,Vector3(center.x,low_top+.14,z+side*(step*.5-.036)),Vector3(.18,.174,.068),tint)
  rod(vents,Vector3(center.x,low_top+.066,z-step*.30),Vector3(center.x,low_top+.211,z+step*.30),.028,tint,4)
 for p in [a,b]:block(cap,Vector3(p.x,(top+bottom)*.5+.045,p.y),Vector3(.25,top-bottom+.09,.25),Color.WHITE)
 for i in range(count):
  if i==count-2 and a.y<0:continue
  var z:float=a.y+.17+(i+.5)*step
  block(cap,Vector3(center.x,top-.005,z),Vector3(.24,.075,step+.004),Color.WHITE*rng.randf_range(.87,1.02))
 var body:=StaticBody3D.new();body.name="PropertyBoundary";body.position=Vector3(center.x,(top+bottom)*.5,center.y);body.set_meta("house_boundary",true)
 var shape:=BoxShape3D.new();shape.size=Vector3(.18,top-bottom,width)
 var col:=CollisionShape3D.new();col.shape=shape;col.set_meta("house_boundary",true);body.add_child(col);add_child(body,true)
 register_solid.call(house,lot,Vector3(center.x,0,center.y),size)

# Low front return joins the service-yard boundary and leaves an open
# 1.35 m approach alongside the house. The original door is unaffected.
func front_court_return() -> void:
 var a:=Vector2(4.67,3.48);var b:=Vector2(6.14,3.48)
 var center:Vector2=(a+b)*.5
 var width:float=a.distance_to(b)
 var local_extent:=Vector2(width,.18)
 var at:Vector3=house.basis*Vector3(center.x,0,center.y)
 var world_center:Vector2=lot.position+Vector2(at.x,at.z)
 var yaw:float=house.rotation.y
 var ext:=Vector2(absf(cos(yaw))*local_extent.x+absf(sin(yaw))*local_extent.y,absf(sin(yaw))*local_extent.x+absf(cos(yaw))*local_extent.y)
 var rect:=Rect2(world_center-ext*.5,ext)
 for existing in house.get_parent().get_meta("town_solids",[]):
  if rect.grow(.025).intersects(existing):return
 var mortar:=batch("ServiceGateReturn",boundary_material())
 var bars:=batch("ServiceGateIron",plain("court_gate_iron",Color("#6d6251"),"res://assets/textures/terrain_cc0/metal/albedo.jpg"))
 var low:float=minf(level(a.x,a.y),level(b.x,b.y))-.025
 var top:float=maxf(level(a.x,a.y),level(b.x,b.y))+.65
 var base_top:float=top-.32
 block(mortar,Vector3(center.x,(base_top+low)*.5,center.y),Vector3(width,base_top-low,.18),Color.WHITE)
 for x in [a.x+.095,b.x-.095]:
  block(mortar,Vector3(x,(top+low)*.5,center.y),Vector3(.19,top-low,.22),Color.WHITE)
  block(mortar,Vector3(x,top+.027,center.y),Vector3(.23,.054,.25),Color.WHITE)
 block(mortar,Vector3(center.x,base_top+.025,center.y),Vector3(width-.30,.05,.22),Color.WHITE)
 rod(bars,Vector3(a.x+.19,base_top+.08,center.y),Vector3(b.x-.19,base_top+.08,center.y),.022,Color.WHITE,4)
 rod(bars,Vector3(a.x+.19,top-.045,center.y),Vector3(b.x-.19,top-.045,center.y),.019,Color.WHITE,4)
 for i in range(7):
  var x:float=lerpf(a.x+.24,b.x-.24,float(i)/6.0)
  var bottom:=Vector3(x,base_top+.06,center.y)
  var head:=Vector3(x+(.045 if i==4 else 0.0),top-.025,center.y+(.05 if i==4 else 0.0))
  rod(bars,bottom,head,.012,Color.WHITE*rng.randf_range(.76,1.04),5)
  if i!=4:rod(bars,head,head+Vector3.UP*.048,.018,Color.WHITE,5)
 var body:=StaticBody3D.new();body.name="ServiceGateReturnSolid";body.position=Vector3(center.x,(top+low)*.5,center.y);add_child(body)
 var shape:=BoxShape3D.new();shape.size=Vector3(width,top-low,.18)
 var col:=CollisionShape3D.new();col.shape=shape;body.add_child(col)
 register_solid.call(house,lot,Vector3(center.x,0,center.y),local_extent)

func build_yard_court() -> void:
 # Pots and vegetation on the visible service side, clear of the existing
 # wash basin, planter, rear limits, and the central 0.9m door.
 var court_mat:=tile_material("court",Color("#998d77"),2.0,"res://assets/models/house_model/concrete.jpg")
 var court:=batch("ServiceCourt",court_mat)
 # Terrain-conforming cement apron, fitted to the existing wash and garden.
 for ix in range(8):
  for iz in range(22):
   var x:float=lerpf(3.23,6.08,float(ix)/8);var xx:float=lerpf(3.23,6.08,float(ix+1)/8)
   var z:float=lerpf(-3.66,3.56,float(iz)/22);var zz:float=lerpf(-3.66,3.56,float(iz+1)/22)
   var bx:float=xx;var cx:float=xx
   if ix==7:
    bx-=.045+.065*pow(absf(sin(z*2.7+.3)),2)
    cx-=.045+.065*pow(absf(sin(zz*2.7+.3)),2)
   var a:=Vector3(x,level(x,z)+.032,z);var b:=Vector3(bx,level(bx,z)+.032,z);var c:=Vector3(cx,level(cx,zz)+.032,zz);var d:=Vector3(x,level(x,zz)+.032,zz)
   quad(court,a,b,c,d,Vector3.UP,Color.WHITE)
   if ix==7:
    var rim:=batch("WeatheredCourtEdge",tile_material("court_edge",Color("#998b72"),3.0,"res://assets/models/house_model/concrete.jpg"))
    quad(rim,b,c,c-Vector3.UP*.045,b-Vector3.UP*.045,Vector3.RIGHT,Color.WHITE*.92)

func build_yard_growth() -> void:
 var weeds:Array[Vector2]=[]
 for z in [-3.60,-3.28,-2.95,-2.37,-1.59,-1.33,-.92,.18,1.28,1.47,2.45,2.83,3.36,3.53]:
  weeds.append(Vector2(3.15+rng.randf_range(0,.18),z+rng.randf_range(-.07,.07)))
 for x in [-2.82,-2.67,-2.38,-1.90,-1.65,1.63,2.14,2.35,2.74]:
  weeds.append(Vector2(x+rng.randf_range(-.065,.065),4.12+rng.randf_range(.01,.20)))
 for spec in [[Vector2(-2.48,4.16),Vector2(.44,.13)],[Vector2(-1.38,4.16),Vector2(.36,.13)],[Vector2(2.32,4.17),Vector2(.48,.14)]]:
  soil_island(spec[0],spec[1])
 grass_edge(weeds)
 var roots:Array[Vector2]=[Vector2(3.20,-3.30),Vector2(3.22,-.72),Vector2(3.22,1.48),Vector2(3.24,3.48),Vector2(-2.78,4.18),Vector2(2.70,4.18)]
 border_growth(roots)
 for spec in [[Vector2(3.47,-1.60),.21,.36,Color("#9d7859")],[Vector2(3.40,.86),.24,.43,Color("#747d64")],[Vector2(3.43,3.46),.22,.30,Color("#92775e")]]:
  var p:Vector2=spec[0];var anchor:=Node3D.new();anchor.position=Vector3(p.x,level(p.x,p.y)+.035,p.y);add_child(anchor)
  Finish.vessel(anchor,spec[1],spec[2],spec[3],true)

func build_yard_fixtures() -> void:
 var court_mat:ShaderMaterial=materials["court"]
 # Rebuild the three existing yard fixtures inside their original collision
 # footprints, using local geometry and the original world-aligned extents.
 var concrete:=batch("GardenConcrete",tile_material("yard_masonry",Color("#9d927b"),3.0,"res://assets/models/house_model/concrete.jpg"))
 var soil:=batch("PlanterSoil",plain("planter_earth",Color("#6d5840"),"res://assets/textures/terrain_cc0/ground/albedo.jpg"))
 var metal:=batch("WashHardware",plain("tap_metal",Color("#73776b"),"res://assets/textures/terrain_cc0/metal/albedo.jpg"))
 var interior:=batch("BasinInterior",tile_material("bowl",Color("#7a7868"),3.0,"res://assets/models/house_model/concrete.jpg"))
 var inverse_basis:Basis=house.basis.inverse()
 for record in house.get_parent().get_meta("residential_yards",[]):
  if record.site!=SITE:continue
  var center:Vector2=record.rect.get_center()-lot.position
  var local:Vector3=inverse_basis*Vector3(center.x,0,center.y)
  local.y=level(local.x,local.z)
  var size:Vector2=record.rect.size
  if record.kind in ["planter","wash","boundary"]:
   var projected:Vector2=Vector2(absf(inverse_basis.x.x)*size.x+absf(inverse_basis.z.x)*size.y,absf(inverse_basis.x.z)*size.x+absf(inverse_basis.z.z)*size.y)
   court_mat.set_shader_parameter("contact_"+record.kind,Vector4(local.x,local.z,projected.x*.58,projected.y*.58))
  if record.kind=="planter":
   block(concrete,local+Vector3.UP*.13,Vector3(size.x,.26,size.y),Color.WHITE,inverse_basis)
   block(soil,local+Vector3.UP*.26,Vector3(size.x-.20,.025,size.y-.20),Color.WHITE,inverse_basis)
   for side in [-1.0,1.0]:
    block(concrete,local+inverse_basis*Vector3(0,.29,side*(size.y*.5-.055)),Vector3(size.x,.09,.11),Color.WHITE,inverse_basis)
    block(concrete,local+inverse_basis*Vector3(side*(size.x*.5-.055),.29,0),Vector3(.11,.09,size.y-.22),Color.WHITE,inverse_basis)
   var planter:=Node3D.new();planter.name="PlantedGarden";planter.position=local+Vector3.UP*.29;add_child(planter)
   for i in range(4):
    var anchor:=Node3D.new();anchor.position=inverse_basis*Vector3((i-1.5)*.34,0,.09*sin(i*2.0));planter.add_child(anchor)
    Finish.plant(anchor,"banana" if i==1 else ("shrub2" if i==2 else "shrub1"),1.38 if i==1 else .88,float(i)*1.4)
  elif record.kind=="wash":
   for side in [-1.0,1.0]:
    block(concrete,local+inverse_basis*Vector3(side*.40,.285,0),Vector3(.19,.57,.66),Color.WHITE,inverse_basis)
    block(concrete,local+inverse_basis*Vector3(side*.40,.048,0),Vector3(.24,.096,.74),Color.WHITE,inverse_basis)
   block(concrete,local+Vector3.UP*.60,Vector3(1.10,.11,.81),Color.WHITE,inverse_basis)
   for side in [-1.0,1.0]:
    block(concrete,local+inverse_basis*Vector3(side*.48,.724,0),Vector3(.14,.135,.82),Color.WHITE,inverse_basis)
    block(concrete,local+inverse_basis*Vector3(0,.724,side*.35),Vector3(.82,.135,.12),Color.WHITE,inverse_basis)
   block(interior,local+inverse_basis*Vector3(-.18,.66,0),Vector3(.60,.018,.55),Color.WHITE,inverse_basis)
   block(concrete,local+inverse_basis*Vector3(.31,.72,0),Vector3(.25,.07,.56),Color.WHITE,inverse_basis)
   for i in range(5):block(interior,local+inverse_basis*Vector3(.31,.759,-.20+i*.10),Vector3(.25,.014,.025),Color.WHITE,inverse_basis)
   var drain:Vector3=local+inverse_basis*Vector3(-.24,.675,.03)
   rod(metal,drain,drain+Vector3.UP*.016,.035,Color.WHITE,12)
   var tap:Vector3=local+inverse_basis*Vector3(-.24,.80,-.35)
   rod(metal,tap,tap+Vector3.UP*.18,.025,Color.WHITE,10)
   rod(metal,tap+Vector3.UP*.18,tap+inverse_basis*Vector3(0,.18,.14),.023,Color.WHITE,10)
   rod(metal,tap+inverse_basis*Vector3(0,.18,.14),tap+inverse_basis*Vector3(0,.13,.14),.023,Color.WHITE,10)
   rod(metal,tap+Vector3.UP*.12+inverse_basis*Vector3(-.065,0,0),tap+Vector3.UP*.12+inverse_basis*Vector3(.065,0,0),.015,Color.WHITE,8)
   var bucket:=Node3D.new();bucket.name="WashPail";bucket.position=local+inverse_basis*Vector3(.16,.015,0);add_child(bucket)
   Finish.vessel(bucket,.15,.24,Color("#77877c"),false)
   # A folded hand towel on the drainboard with actual curved drape.
   var towel:=batch("WashTowel",plain("wash_towel",Color("#7e8c7d"),"res://assets/models/house_model/wall.jpg"))
   for j in range(6):
    var x0:float=.23+j*.043;var x1:float=x0+.043
    var y0:float=.802+.009*sin(j*1.7);var y1:float=.802+.009*sin((j+1)*1.7)
    var va:Vector3=local+inverse_basis*Vector3(x0,y0,.14);var vb:Vector3=local+inverse_basis*Vector3(x1,y1,.14)
    var vc:Vector3=local+inverse_basis*Vector3(x1,y1,.40);var vd:Vector3=local+inverse_basis*Vector3(x0,y0,.40)
    quad(towel,va,vb,vc,vd,Vector3.UP,Color.WHITE)
    quad(towel,vd,vc,local+inverse_basis*Vector3(x1,.63+.015*sin(j),.425),local+inverse_basis*Vector3(x0,.63+.015*cos(j),.425),inverse_basis*Vector3.BACK,Color.WHITE)
  elif record.kind=="boundary":
   for i in range(5):
    var x:float=(i-2)*.42
    block(concrete,local+inverse_basis*Vector3(x,.105,0),Vector3(.406,.21,.36),Color.WHITE,inverse_basis)
    if i!=2:
     block(concrete,local+inverse_basis*Vector3(x,.273,0),Vector3(.40,.125,.35),Color.WHITE,inverse_basis)
     block(concrete,local+inverse_basis*Vector3(x,.345,0),Vector3(.415,.026,.38),Color.WHITE,inverse_basis)
   for i in range(4):
    var q:Vector3=local+inverse_basis*Vector3(.08*i-.13,.21,.04*sin(i))
    broken_stone(concrete,q,Vector3(.13,.07,.14),Color.WHITE)

func build_yard_domestic() -> void:
 var court_mat:ShaderMaterial=materials["court"]
 # A coherent washing station: a mounted photographic hose, a real
 # weathered wooden chair and an old water container, all clear of the door.
 Finish.domestic_prop(self,"garden_hose_wall_mounted_01",Vector3(3.015,1.24,-.86),PI*.5,.86)
 var chair_anchor:=Node3D.new();chair_anchor.name="ServiceChair"
 chair_anchor.position=Vector3(3.68,level(3.68,2.78)+.055,2.78);add_child(chair_anchor)
 var chair:=RealProps.fit(chair_anchor,"painted_wooden_chair_02",Vector3(.48,.86,.55),-.28,false,true)
 if is_instance_valid(chair):
  var triangles:int=0
  for item in RealProps.parts(chair):
   triangles+=Finish.compact_domestic(item as MeshInstance3D,.014,Color(.77,.75,.66),true)
  chair_anchor.set_meta("chair_triangles",triangles)
  var report:Dictionary=RealProps.inspect(chair,chair_anchor)
  if report.valid:
   var bounds:AABB=report.bounds
   var body:=StaticBody3D.new();body.name="ChairSolid";chair_anchor.add_child(body)
   var shape:=BoxShape3D.new();shape.size=bounds.size
   var collision:=CollisionShape3D.new();collision.shape=shape;collision.position=bounds.get_center();body.add_child(collision)
   register_solid.call(house,lot,chair_anchor.position+bounds.get_center(),Vector2(bounds.size.x,bounds.size.z))
   var contact:Vector3=chair_anchor.position+bounds.get_center()
   court_mat.set_shader_parameter("contact_chair",Vector4(contact.x,contact.z,bounds.size.x*.63,bounds.size.z*.63))
 # Clay jar next to the basin with a hollow lip and an actual lid.
 var jar:=Node3D.new();jar.name="WaterJar";jar.position=Vector3(5.70,level(5.70,-.40)+.037,-.40);add_child(jar)
 Finish.vessel(jar,.25,.54,Color("#92704d"),false)
 # Empty left forecourt: pots and a low, wall-adjacent garden cluster on
 # the original terrace, with no new solid obstacles in the entry route.
 for spec in [[Vector2(-3.48,-.75),.23,.39],[Vector2(-3.42,.04),.18,.27],[Vector2(-3.47,1.0),.26,.46]]:
  var pos:Vector2=spec[0];var anchor:=Node3D.new();anchor.position=Vector3(pos.x,level(pos.x,pos.y)+.105,pos.y);add_child(anchor)
  Finish.vessel(anchor,spec[1],spec[2],Color("#92745c"),true)
 # A low weathered terracotta edging around the empty court garden
 # is made of real half-buried, chipped masonry, not an overlay.
 var garden_edge:=batch("TerraceEdging",plain("terrace_clay",Color("#92745b"),"res://assets/textures/terrain_cc0/brick/albedo.jpg"))
 for j in range(15):
  var z:float=-1.45+j*.205
  var x:float=-3.94+.05*sin(j*.73)
  if j in [3,11]:
   broken_stone(garden_edge,Vector3(x,level(x,z)+.10,z),Vector3(.13,.07,.16),Color.WHITE)
  else:
   block(garden_edge,Vector3(x,level(x,z)+.135,z),Vector3(.13,.09,.193),Color.WHITE*rng.randf_range(.83,1.02),Basis(Vector3.UP,.04*sin(j)))

func build_yard_terrace() -> void:
 # A planted masonry bed belongs to the existing west terrace, beside
 # its boundary rather than across the approach. Preserve the old solids.
 var bed_center:=Vector2(-5.65,.66)
 var bed_size:=Vector2(.67,2.04)
 var rotated:Vector3=house.basis*Vector3(bed_center.x,0,bed_center.y)
 var world_center:Vector2=lot.position+Vector2(rotated.x,rotated.z)
 var yaw:float=house.rotation.y
 var ext:=Vector2(absf(cos(yaw))*bed_size.x+absf(sin(yaw))*bed_size.y,absf(sin(yaw))*bed_size.x+absf(cos(yaw))*bed_size.y)
 var bounds:=Rect2(world_center-ext*.5,ext)
 var safe:bool=true
 for existing in house.get_parent().get_meta("town_solids",[]):
  if bounds.grow(.12).intersects(existing):safe=false
 if safe:
  var garden:=batch("TerraceRaisedBed",tile_material("terrace_bed",Color("#a1927a"),3.0,"res://assets/models/house_model/concrete.jpg"))
  var earth:=batch("TerraceBedEarth",plain("terrace_earth",Color("#6e6149"),"res://assets/textures/terrain_cc0/ground/albedo.jpg"))
  var bottom:float=level(bed_center.x,bed_center.y)+.10
  var at:=Vector3(bed_center.x,bottom,bed_center.y)
  block(garden,at+Vector3.UP*.12,Vector3(.67,.24,2.04),Color.WHITE)
  block(earth,at+Vector3.UP*.243,Vector3(.51,.035,1.87),Color.WHITE)
  for sign_value in [-1.0,1.0]:
   for i in range(8):
    var z:float=-.892+i*.255
    if sign_value>0 and i==5:
     broken_stone(garden,at+Vector3(sign_value*.29,.23,z),Vector3(.13,.09,.20),Color.WHITE)
    else:block(garden,at+Vector3(sign_value*.29,.275,z),Vector3(.12,.10,.249),Color.WHITE*rng.randf_range(.84,1.02))
   block(garden,at+Vector3(0,.275,sign_value*.96),Vector3(.56,.10,.12),Color.WHITE)
  var planted:=Node3D.new();planted.name="TerraceGarden";planted.position=at+Vector3.UP*.27;add_child(planted)
  for i in range(5):
   var plant:=Node3D.new();plant.position=Vector3(.07*sin(i*2.2),0,-.79+i*.39);planted.add_child(plant)
   Finish.plant(plant,"banana" if i==1 else ("shrub2" if i%2==0 else "shrub1"),.88 if i==1 else .57,float(i)*1.7)
  var body:=StaticBody3D.new();body.name="TerraceGardenSolid";body.position=at+Vector3.UP*.15;add_child(body)
  var shape:=BoxShape3D.new();shape.size=Vector3(.67,.30,2.04)
  var col:=CollisionShape3D.new();col.shape=shape;body.add_child(col)
  register_solid.call(house,lot,Vector3(bed_center.x,0,bed_center.y),bed_size)

func build_yard_bench() -> void:
 var yaw:float=house.rotation.y
 # Compact domestic sitting corner on the opposite court. All solid
 # pieces share a measured collision and preserve the central circulation.
 var bench_at:=Vector2(-4.94,2.55);var bench_extent:=Vector2(1.36,.50)
 var bench_rotated:Vector3=house.basis*Vector3(bench_at.x,0,bench_at.y)
 var bench_world:Vector2=lot.position+Vector2(bench_rotated.x,bench_rotated.z)
 var bench_expanded:=Vector2(absf(cos(yaw))*bench_extent.x+absf(sin(yaw))*bench_extent.y,absf(sin(yaw))*bench_extent.x+absf(cos(yaw))*bench_extent.y)
 var bench_rect:=Rect2(bench_world-bench_expanded*.5,bench_expanded)
 var bench_safe:bool=true
 for existing in house.get_parent().get_meta("town_solids",[]):
  if bench_rect.grow(.12).intersects(existing):bench_safe=false
 if bench_safe:
  var bench_wood:=batch("TerraceBenchWood",plain("bench_wood",Color("#88735a"),"res://assets/textures/terrain_cc0/wood_planks/albedo.jpg"))
  var bench_iron:=batch("TerraceBenchIron",plain("bench_iron",Color("#665f51"),"res://assets/textures/terrain_cc0/metal/albedo.jpg"))
  var at:=Vector3(bench_at.x,level(bench_at.x,bench_at.y)+.105,bench_at.y)
  for sign_value in [-1.0,1.0]:
   var x:float=sign_value*.51
   for z in [-.19,.19]:
    var foot:=at+Vector3(x,0,z)
    rod(bench_iron,foot,at+Vector3(x,.43,z*.75),.027,Color.WHITE,6)
    block(bench_iron,foot+Vector3.UP*.017,Vector3(.088,.034,.09),Color.WHITE)
   rod(bench_iron,at+Vector3(x,.39,-.14),at+Vector3(x,.80,-.24),.028,Color.WHITE,6)
   rod(bench_iron,at+Vector3(x,.18,-.18),at+Vector3(x,.18,.18),.019,Color.WHITE,6)
  for i in range(4):
   block(bench_wood,at+Vector3(0,.44,-.17+i*.114),Vector3(1.36,.045,.103),Color.WHITE*rng.randf_range(.86,1.05))
  for i in range(3):
   block(bench_wood,at+Vector3(0,.59+i*.096,-.226-i*.012),Vector3(1.36,.079,.039),Color.WHITE*rng.randf_range(.84,1.02),Basis(Vector3.RIGHT,-.12))
  var body:=StaticBody3D.new();body.name="TerraceBenchSolid";body.position=at+Vector3.UP*.40;add_child(body)
  var shape:=BoxShape3D.new();shape.size=Vector3(1.36,.80,.50)
  var col:=CollisionShape3D.new();col.shape=shape;body.add_child(col)
  register_solid.call(house,lot,Vector3(bench_at.x,0,bench_at.y),bench_extent)

func build_yard_perimeter() -> void:
 # Grounded weed clusters at the outside perimeter, preserving the access gap.
 var border:Array[Vector2]=[]
 for z in [-3.31,-2.95,-2.61,-2.26,-1.90,-1.50,.72,1.04,1.40,1.76,2.12,2.48,2.84,3.14]:
  border.append(Vector2(6.08,z))
 border_growth(border)
 var creeper:=batch("GardenWallCreeper",Art.mesh_for("tree").surface_get_material(0))
 var creeper_stem:=batch("GardenWallStems",plain("garden_stems",Color("#74684a")))
 for z in [-3.15,-2.88,-2.62]:
  var h:float=level(6.12,z)+.68
  var a:=Vector3(6.08,level(6.08,z)+.05,z)
  var b:=Vector3(6.24,h,z+.05)
  rod(creeper_stem,a,b,.009,Color.WHITE,4)
  for j in range(8):
   var start:Vector3=a.lerp(b,float(j+1)/8.0)
   var d:=Vector3(.15+rng.randf_range(-.1,.1),rng.randf_range(-.10,.16),rng.randf_range(-.3,.3)).normalized()
   Art.spray(creeper,start,d,.21,.12,Color("#53633d").lerp(Color("#78824d"),rng.randf()),rng,Vector3.RIGHT)
 # Small terracotta pots grouped at the exterior corner, supported by
 # soil and worn edging, not randomly placed throughout the circulation lane.
 var bed:=batch("ServiceGardenSoil",plain("service_garden_earth",Color("#817252"),"res://assets/textures/terrain_cc0/ground/albedo.jpg"))
 var kerb:=batch("ServiceGardenEdging",tile_material("small_kerb",Color("#9c8770"),3.0,"res://assets/models/house_model/concrete.jpg"))
 for i in range(6):
  var z0:float=2.87+i*.12;var z1:float=z0+.12
  var x0:float=3.16;var x1:float=3.65+.04*sin(i*1.7)
  quad(bed,Vector3(x0,level(x0,z0)+.044,z0),Vector3(x1,level(x1,z0)+.044,z0),Vector3(x1,level(x1,z1)+.044,z1),Vector3(x0,level(x0,z1)+.044,z1),Vector3.UP,Color.WHITE)
  if i!=3:block(kerb,Vector3(x1,level(x1,z0)+.065,z0+.058),Vector3(.10,.088,.115),Color.WHITE*rng.randf_range(.83,1.03))
  else:broken_stone(kerb,Vector3(x1,level(x1,z0)+.022,z0+.06),Vector3(.10,.07,.10),Color.WHITE)
 # A drain from the eave to the surface next to the basin, physically attached.
 var pipe:=batch("Downpipe",plain("pipe",Color("#827d6c"),"res://assets/textures/terrain_cc0/metal/albedo.jpg"))
 rod(pipe,Vector3(3.35,2.52,-3.58),Vector3(3.06,2.32,-3.58),.047,Color.WHITE,10)
 rod(pipe,Vector3(3.06,2.32,-3.58),Vector3(3.06,.55,-3.58),.047,Color.WHITE,10)
 rod(pipe,Vector3(3.06,.55,-3.58),Vector3(3.27,.37,-3.58),.038,Color.WHITE,8)
 for y in [.75,1.45,2.22]:block(pipe,Vector3(3.04,y,-3.58),Vector3(.14,.055,.12),Color.WHITE)
 # Two low perimeter returns, outside existing fixtures, with a 1.45m
 # access gap. The inherited routine creates real collision and nav bounds.
 tile_boundary(Vector2(6.30,-3.54),Vector2(6.30,-1.05))
 tile_boundary(Vector2(6.30,.40),Vector2(6.30,3.36))
 front_court_return()

func build_yard_vine() -> void:
 # Climbing plant rooted at the corner, deliberately lower than the roof.
 var vine:=batch("CornerVine",Art.mesh_for("tree").surface_get_material(0))
 var stems:=batch("CornerVineStems",plain("vine_stems",Color("#706345")))
 var root_point:=Vector3(3.09,level(3.09,3.85)+.02,3.85)
 var previous:Vector3=root_point
 for i in range(19):
  var at:=Vector3(3.075+.035*sin(i*.84),lerpf(root_point.y,2.45,float(i+1)/19.0),3.85+.10*sin(i*.52))
  rod(stems,previous,at,.009,Color.WHITE,4);previous=at
  for j in range(4):
   var direction:=Vector3(rng.randf_range(.03,.14),rng.randf_range(-.20,.15),rng.randf_range(-.24,.27)).normalized()
   Art.spray(vine,at+direction*.09,direction,rng.randf_range(.18,.32),.11,Color("#4a5e35").lerp(Color("#81905c"),rng.randf()),rng,Vector3.RIGHT)
 # A weathered wall-mounted drying line over the wash area. The fabric
 # hangs in folds over the rope; no new path obstruction or light source.
 var brackets:=batch("DryingBrackets",plain("drying_iron",Color("#736e5d"),"res://assets/textures/terrain_cc0/metal/albedo.jpg"))
 for z in [-2.72,-.64]:
  rod(brackets,Vector3(3.04,2.28,z),Vector3(3.54,2.27,z),.019,Color.WHITE,5)
  rod(brackets,Vector3(3.04,2.05,z),Vector3(3.54,2.27,z),.018,Color.WHITE,5)
 var rope:=batch("DryingLine",plain("old_line",Color("#8d8064")))
 var cloth:=batch("HangingLaundry",plain("weathered_linen",Color.WHITE,"res://assets/models/house_model/wall.jpg"))
 for i in range(10):
  var z0:float=lerpf(-2.72,-.64,float(i)/10);var z1:float=lerpf(-2.72,-.64,float(i+1)/10)
  rod(rope,Vector3(3.54,2.27-.08*sin(float(i)*PI/10),z0),Vector3(3.54,2.27-.08*sin(float(i+1)*PI/10),z1),.007,Color.WHITE,4)
 for spec in [[-2.39,.48,.56,Color("#9c9b86")],[-1.58,.60,.42,Color("#7b8b83")]]:
  for j in range(8):
   var z0:float=spec[0]+spec[1]*float(j)/8;var z1:float=spec[0]+spec[1]*float(j+1)/8
   var x0:float=3.54+.035*sin(j*1.6);var x1:float=3.54+.035*sin((j+1)*1.6)
   var top:float=2.22
   quad(cloth,Vector3(x0,top,z0),Vector3(x1,top,z1),Vector3(x1+.04,top-spec[2]+.018*sin(j),z1),Vector3(x0+.04,top-spec[2]+.022*cos(j),z0),Vector3.RIGHT,spec[3])
 # A small group of fallen clay fragments below the damaged eave.
 var fallen:=batch("FallenClay",plain("fallen_clay",Color("#8e5c43"),"res://assets/models/house_model/concrete.jpg"))
 for i in range(7):
  var p:=Vector2(3.56+rng.randf_range(.0,.36),1.25+rng.randf_range(-.24,.25))
  broken_stone(fallen,Vector3(p.x,level(p.x,p.y)+.035,p.y),Vector3(.17,.05,.13),Color.WHITE)
 # Existing garden fixtures and perimeter walls are preserved, not duplicated.
 var stones:=batch("GardenDebris",plain("yard_stones",Color("#928773"),"res://assets/models/house_model/concrete.jpg"))
 for i in range(8):
  var p:=Vector2(3.24+rng.randf_range(.0,.28),rng.randf_range(-3.6,3.55))
  broken_stone(stones,Vector3(p.x,level(p.x,p.y)+.01,p.y),Vector3(.10,.06,.11),Color.WHITE)

func _process(delta:float) -> void:
 if not is_instance_valid(porch):return
 clock+=delta
 if clock<.075:return
 clock=0.0
 var world_scene:Node=house.get_parent().get_parent().get_parent()
 var actor=world_scene.get("player") if world_scene!=null and "player" in world_scene else null
 if not is_instance_valid(actor):return
 var p:Vector3=to_local(actor.global_position)
 var inside:bool=absf(p.x)<1.28 and p.z>4.02 and p.z<4.81 and p.y<1.8
 porch.material_override=porch_clear if inside else porch_opaque
 porch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if inside else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
