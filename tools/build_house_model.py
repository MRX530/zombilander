"""Build one 6x8 m Dominican masonry house, using Blender geometry only.
Blender Z-up -> glTF Y-up. All authored coordinates below are Godot metres.
Run from repository root: blender -b --python tools/build_house_model.py
"""
import bpy,math,random,json
from pathlib import Path
from mathutils import Vector
ROOT=Path("assets/models/house_model").resolve()
bpy.ops.object.select_all(action="SELECT");bpy.ops.object.delete(use_global=False)
rng=random.Random(19403)
parts=[]
def xyz(p):return (p[0],-p[2],p[1])
def color(h):return tuple(int(h[i:i+2],16)/255 for i in (0,2,4))+(1,)
def material(name,tint,tex=None,normal=None,rough=.9,metal=0):
 m=bpy.data.materials.new(name);m.diffuse_color=color(tint);m.use_nodes=True
 n=m.node_tree.nodes;p=n.get("Principled BSDF");p.inputs["Base Color"].default_value=color(tint);p.inputs["Roughness"].default_value=rough;p.inputs["Metallic"].default_value=metal
 if tex:
  t=n.new("ShaderNodeTexImage");t.image=bpy.data.images.load(str(tex),check_existing=True);m.node_tree.links.new(t.outputs["Color"],p.inputs["Base Color"])
 if normal:
  t=n.new("ShaderNodeTexImage");t.image=bpy.data.images.load(str(normal),check_existing=True);t.image.colorspace_settings.name="Non-Color"
  norm=n.new("ShaderNodeNormalMap");norm.inputs["Strength"].default_value=.38;m.node_tree.links.new(t.outputs["Color"],norm.inputs["Color"]);m.node_tree.links.new(norm.outputs["Normal"],p.inputs["Normal"])
 return m
T=Path("assets/textures/terrain_cc0").resolve()
def photo(name,tex,norm=None,rough=.94):return material(name,"c0c0b4",ROOT/(tex+".jpg"),ROOT/(norm+".jpg") if norm else None,rough)
wall=photo("01_Faded_masonry","wall","wall_normal")
warm=photo("02_Repair_plaster","wall_warm","wall_normal")
cream=photo("03_Sill_trim","cream","wall_normal")
plinth=photo("04_Damp_plinth","plinth","wall_normal")
concrete=photo("05_Weathered_concrete","concrete","concrete_normal")
zinc=photo("06_Corrugated_iron","zinc","zinc_normal",.8)
brick=material("07_Exposed_masonry","8b6f57",T/"brick/albedo.jpg",T/"brick/normal.jpg")
wood=material("08_Wood","746654",T/"wood_planks/albedo.jpg",T/"wood_planks/normal.jpg")
iron=material("09_Iron","3e463d",None,None,.73,.32)
rust=material("10_Rust","7a5140",None,None,.88,.13)
glass=material("11_Window_dark","293a3b",None,None,.48)
tank=material("12_Black_polyethylene","303833",None,None,.78)
pipe=material("13_PVC","a7a89b",None,None,.84)
black=material("14_Interior_shadow","292c27",None,None,1.0)
def active(o):
 bpy.ops.object.select_all(action="DESELECT");o.select_set(True);bpy.context.view_layer.objects.active=o
def uv(o,repeat=1.25):
 me=o.data
 layer=me.uv_layers.active or me.uv_layers.new(name="UVMap")
 for poly in me.polygons:
  n=poly.normal
  axis=max(range(3),key=lambda i:abs(n[i]))
  axes=[j for j in range(3) if j!=axis]
  for li in poly.loop_indices:
   p=o.matrix_world@me.vertices[me.loops[li].vertex_index].co
   layer.data[li].uv=(p[axes[0]]/repeat,p[axes[1]]/repeat)
def box(name,p,size,mat,bevel=.015,rot=0,register=True):
 bpy.ops.mesh.primitive_cube_add(size=1,location=xyz(p))
 o=bpy.context.object;o.name=name;o.dimensions=(size[0],size[2],size[1]);o.rotation_euler.z=-rot
 bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
 if bevel and min(size)>.009:
  m=o.modifiers.new("Real_edge_bevel","BEVEL");m.width=min(bevel,min(size)*.20);m.segments=1
  bpy.ops.object.modifier_apply(modifier=m.name)
 if mat:o.data.materials.append(mat)
 uv(o,.8 if mat in [wood,zinc,brick] else 1.65)
 if register:parts.append(o)
 return o
def mesh(name,verts,faces,mat):
 me=bpy.data.meshes.new(name);me.from_pydata([xyz(p) for p in verts],[],faces);me.update()
 o=bpy.data.objects.new(name,me);bpy.context.collection.objects.link(o);o.data.materials.append(mat);uv(o,1.5);parts.append(o);return o
def rod(name,a,b,r,mat,segments=10):
 aa,bb=Vector(xyz(a)),Vector(xyz(b));d=bb-aa
 bpy.ops.mesh.primitive_cylinder_add(vertices=segments,radius=r,depth=d.length,location=(aa+bb)*.5)
 o=bpy.context.object;o.name=name;o.rotation_euler=d.to_track_quat("Z","Y").to_euler();o.data.materials.append(mat)
 for f in o.data.polygons:f.use_smooth=len(f.vertices)==4
 uv(o,.8);parts.append(o);return o
H=2.628;W=6.;D=8.
def wallbox(name,side,u0,u1,y0,y1,mat=wall,depth=.24,offset=0):
 if u1-u0<.001 or y1-y0<.001:return
 if side in ["front","rear"]:
  z=(D/2-depth/2+offset)*(1 if side=="front" else -1)
  return box(name,((u0+u1)/2,(y0+y1)/2,z),(u1-u0,y1-y0,depth),mat)
 x=(W/2-depth/2+offset)*(1 if side=="right" else -1)
 return box(name,(x,(y0+y1)/2,(u0+u1)/2),(depth,y1-y0,u1-u0),mat)
def onwall(side,u,y,d=.04):
 if side=="front":return (u,y,4+d)
 if side=="rear":return (u,y,-4-d)
 if side=="left":return (-3-d,y,u)
 return (3+d,y,u)
def facebox(name,side,u,y,width,height,depth,mat,d=.06,bevel=.008):
 sz=(width,height,depth) if side in ["front","rear"] else (depth,height,width)
 return box(name,onwall(side,u,y,d),sz,mat,bevel)
def opening(side,u,y,w,h,door=False,boards=False):
 # Thick sills, recessed interior and distinct frame profiles.
 if door:
  for sg in [-1,1]:
   facebox("door_jamb",side,u+sg*(w/2+.055),h/2,.11,h,.16,cream,.055)
  facebox("door_lintel",side,u,h+.07,w+.23,.14,.18,cream,.05)
  # Door leaf is open inward, clear width exactly 0.90 m.
  leaf=box("Open_wooden_door",(-.40,1.04,3.51),(.072,2.04,.84),wood,.012)
  for yv in [.40,1.20,1.86]:box("Door_panel",(-.444,yv,3.51),(.02,.14,.65),warm,.004)
  rod("Handle",(-.47,1.04,3.18),(-.52,1.04,3.18),.025,iron)
  return
 facebox("Window_recess",side,u,y,w-.05,h-.05,.035,glass,-.17,.005)
 for sg in [-1,1]:
  facebox("Deep_jamb",side,u+sg*(w/2+.045),y,.105,h+.16,.14,cream,.025)
  facebox("Horizontal_frame",side,u,y+sg*(h/2+.045),w+.20,.105,.14,cream,.025)
 facebox("Drip_sill",side,u,y-h/2-.09,w+.30,.12,.28,concrete,.085)
 # Old metal louvre blades, offset at different depths from the security bars.
 for k in range(5):
  facebox("Louvre",side,u,y-h/2+.09+k*(h-.18)/4,w-.13,.074,.075,iron,-.095,.004)
 for k in range(6):
  facebox("Iron_bar",side,u-w*.42+k*w*.168,y,.022,h+.02,.024,iron,.107,.003)
 for sg in [-1,1]:
  facebox("Grille_crossbar",side,u,y+sg*h*.28,w+.02,.028,.034,iron,.11,.003)
 if boards:
  for k in range(2):facebox("Broken_shutter",side,u-.20,y-.24+k*.37,w*.55,.16,.05,wood,.145,.01)
def build_wall(side,L,opens):
 cursor=-L/2
 for u,y,w,h,door,boards in sorted(opens):
  lo,hi=u-w/2,u+w/2
  wallbox(side+"_pier",side,cursor,lo,0,H,wall)
  low,high=(0,h) if door else (y-h/2,y+h/2)
  wallbox(side+"_under",side,lo,hi,0,low,warm if side=="rear" else wall)
  wallbox(side+"_header",side,lo,hi,high,H,wall)
  opening(side,u,y,w,h,door,boards);cursor=hi
 wallbox(side+"_pier",side,cursor,L/2,0,H,wall)
 # Integrated plinth with a true edge; no door blockage.
 if side=="front":
  for u0,u1 in [(-3,-.47),(.47,3)]:wallbox("Plinth",side,u0,u1,.025,.46,plinth,.052,.026)
 else:wallbox("Plinth",side,-L/2,L/2,.025,.46,plinth,.052,.026)
build_wall("front",6,[(-1.65,1.55,1.18,.90,False,True),(0,1.05,.90,2.1,True,False),(1.65,1.55,1.18,.90,False,False)])
build_wall("rear",6,[(-1.55,1.64,1.35,.78,False,False),(1.55,1.54,1.18,.88,False,True)])
build_wall("left",8,[(-2.03,1.58,1.36,.90,False,False),(1.65,1.58,1.24,.90,False,True)])
build_wall("right",8,[(-2.0,1.58,1.25,.88,False,False),(1.7,1.58,1.28,.88,False,False)])
# Recessed exposed masonry patch in a real plaster skin over a substrate.
# The original panel behind is solid. The brick face is inset from surrounding plaster.
base=box("Masonry_substrate",(.02,.99,-4.014),(1.05,.70,.028),brick,.003)
skin=box("Spalled_plaster",(.02,.99,-4.038),(1.13,.76,.032),wall,.004)
pts=[(-.45,-.21),(-.35,-.29),(-.16,-.22),(.02,-.31),(.27,-.24),(.39,-.09),(.32,.08),(.44,.20),(.18,.28),(-.06,.18),(-.25,.31),(-.37,.12)]
v=[(.02+x,.99+y,z) for z in [-4.16,-3.98] for x,y in pts];n=len(pts)
cut=mesh("Spall_cutter",v,[tuple(range(n-1,-1,-1)),tuple(range(n,2*n))]+[(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)],brick)
parts.remove(cut);active(skin);mod=skin.modifiers.new("Actual_recess","BOOLEAN");mod.operation="DIFFERENCE";mod.object=cut;mod.solver="EXACT";bpy.ops.object.modifier_apply(modifier=mod.name);bpy.data.objects.remove(cut,do_unlink=True);uv(skin,1.65)
# Flat concrete roof, visible thickness, coping, broken parapet segment.
box("Roof_slab",(0,2.75,0),(6.22,.244,8.22),concrete,.032)
box("Drip_edge",(0,2.64,0),(6.32,.075,8.32),cream,.012)
for side in ["front","rear","right"]:
 L=6.18 if side in ["front","rear"] else 8.18
 wallbox("Parapet",side,-L/2,L/2,2.87,3.34,warm,.19,.1)
 wallbox("Coping",side,-L/2,L/2,3.34,3.41,cream,.29,.10)
for a,b in [(-4.09,-2.62),(-1.79,4.09)]:
 wallbox("Broken_parapet", "left",a,b,2.87,3.34,warm,.19,.10)
 wallbox("Coping","left",a,b,3.34,3.41,cream,.29,.10)
for k in range(5):
 u=-2.62+(k+.5)*(.83/5);hh=[.16,.24,.09,.19,.30][k]
 wallbox("Broken_block_core","left",u-.075,u+.075,2.87,2.87+hh,brick,.15,.06)
for k in range(2):
 rod("Bent_rebar",(-3.02,3.07,-2.63),(-3.06,3.14+k*.04,-2.25),.012,rust,8)
# Tinaco lathe with shoulder, ribs, lid and pipework, not stacked cylinders.
def lathe(name,p,profile,mat,steps=32):
 verts=[(p[0]+r*math.cos(i*math.tau/steps),p[1]+h,p[2]+r*math.sin(i*math.tau/steps)) for h,r in profile for i in range(steps)]
 faces=[]
 for j in range(len(profile)-1):
  for i in range(steps):faces.append((j*steps+i,j*steps+(i+1)%steps,(j+1)*steps+(i+1)%steps,(j+1)*steps+i))
 faces.extend([tuple(reversed(range(steps))),tuple(range((len(profile)-1)*steps,len(profile)*steps))])
 o=mesh(name,verts,faces,mat)
 for f in o.data.polygons:f.use_smooth=len(f.vertices)==4
 return o
box("Tank_platform",(-1.78,2.97,-2.62),(1.38,.18,1.38),concrete,.025)
profile=[(0,.36),(.05,.47),(.12,.49)]
for h in [.20,.39,.59,.79,.98]:profile.extend([(h-.025,.49),(h,.53),(h+.035,.49)])
profile.extend([(1.07,.48),(1.16,.38),(1.19,.24),(1.22,.24)])
lathe("Ribbed_tinaco",(-1.78,3.06,-2.62),profile,tank)
lathe("Tinaco_lid",(-1.78,4.28,-2.62),[(0,.25),(.065,.23)],tank,24)
rod("Tank_feed",(-1.78,3.22,-3.12),(-1.78,3.22,-3.68),.027,pipe)
rod("Tank_feed",(-1.78,3.22,-3.68),(-1.78,2.86,-3.68),.027,pipe)
rod("Downpipe",(-2.53,2.77,-4.13),(-2.53,.32,-4.13),.043,pipe)
for y in [.55,1.4,2.2]:facebox("Pipe_clamp","rear",-2.53,y,.16,.045,.13,iron,.10)
# Service gallery: zinc folded panels have a real underside and broken edge.
# Posts are authored at fixed courtyard positions; terrain support adjusted in scene.
for sg in [-1,1]:
 x=-4.12;z=sg*1.65
 box("Gallery_column",(x,.58,z),(.21,2.66,.21),cream,.018)
 box("Gallery_column_base",(x,-.68,z),(.32,.28,.32),concrete,.018)
 box("Gallery_column_cap",(x,1.91,z),(.29,.12,.29),concrete,.01)
box("Gallery_outer_beam",(-4.12,2.02,0),(.15,.17,3.83),wood,.014)
box("Gallery_wall_beam",(-2.99,2.37,0),(.13,.15,3.92),wood,.014)
for j in range(7):
 z=-1.86+j*.62;rod("Gallery_rafter",(-2.96,2.38,z),(-4.32,2.05,z),.048,wood,4)
# Sheet corrugation along Z, downslope in X. Ribs and underside in one mesh.
v=[];f=[];count=39
for i in range(count+1):
 z=-2.04+4.08*i/count
 ridge=.032*(.5+.5*math.cos(i*math.pi))
 outer=-4.40 if not 30<=i<=33 else -4.14+.07*math.sin(i)
 v.extend([(-2.92,2.46+ridge,z),(outer,2.09+ridge,z),(-2.92,2.43+ridge,z),(outer,2.06+ridge,z)])
 if i:
  a=(i-1)*4;b=i*4
  f.extend([(a,a+1,b+1,b),(a+2,b+2,b+3,a+3),(a,b,b+2,a+2),(a+1,a+3,b+3,b+1)])
f.extend([(0,2,3,1),(count*4,count*4+1,count*4+3,count*4+2)])
mesh("Folded_zinc_gallery_roof",v,f,zinc)
# Front threshold within its existing clear aperture; small visual step no new block.
box("Threshold",(0,.02,3.98),(1.03,.04,.22),concrete,.008)
for x in [-2.75,2.75]:
 box("Facade_pilaster",(x,1.30,3.92),(.23,2.60,.19),cream,.014)
box("Entry_canopy",(0,2.47,4.11),(2.05,.15,.54),concrete,.018)
# Electrical meter, wiring, wall fixtures and timber repairs.
box("Meter_box",(-3.10,1.74,2.78),(.18,.36,.27),iron,.02)
box("Meter_glass",(-3.21,1.80,2.78),(.04,.13,.15),glass,.012)
rod("Conduit",(-3.10,1.92,2.78),(-3.10,2.68,2.78),.022,pipe)
box("Rear_lamp_mount",(-.72,2.29,-4.12),(.22,.15,.18),iron,.014)
box("Rear_lamp_lens",(-.72,2.22,-4.18),(.17,.072,.19),cream,.01)
# Group geometry by material so the exported model is not hundreds of draw calls.
groups={}
for o in parts:
 if o.name not in bpy.data.objects:continue
 groups.setdefault(o.data.materials[0].name,[]).append(o)
for name,items in groups.items():
 bpy.ops.object.select_all(action="DESELECT")
 for o in items:o.select_set(True)
 bpy.context.view_layer.objects.active=items[0]
 if len(items)>1:bpy.ops.object.join()
 o=bpy.context.object;o.name=name
 # Preserve exact local metric coordinates and bake transforms into meshes.
 bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
# Pack only source images that are referenced; save original editable Blender file.
bpy.ops.file.pack_all()
bpy.ops.wm.save_as_mainfile(filepath=str(ROOT/"casa_modelo.blend"))
bpy.ops.export_scene.gltf(filepath=str(ROOT/"casa_modelo.glb"),export_format="GLB",export_yup=True,export_apply=True)
stats={}
for o in bpy.context.scene.objects:
 if o.type=="MESH":
  o.data.calc_loop_triangles();stats[o.name]=len(o.data.loop_triangles)
(ROOT/"mesh-stats.json").write_text(json.dumps({"triangles":sum(stats.values()),"mesh_groups":len(stats),"parts":stats},indent=2)+"\n")
print("HOUSE_MESH",json.dumps(stats),sum(stats.values()))
