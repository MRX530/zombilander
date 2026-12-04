"""Optimize one licensed scan for a single hero property; never import the full scan in Godot."""
import bpy,json
from pathlib import Path
from mathutils import Vector
out=Path("assets/models/house_model").resolve();out.mkdir(parents=True,exist_ok=True)
bpy.ops.object.select_all(action="SELECT");bpy.ops.object.delete(use_global=False)
bpy.ops.import_scene.gltf(filepath="/tmp/island-tree-02/model.gltf")
meshes=[o for o in bpy.context.scene.objects if o.type=="MESH"]
stats={}
total=0
for o in meshes:o.data.calc_loop_triangles();total+=len(o.data.loop_triangles)
print("TREE_ORIGINAL_TRIANGLES",total)
# Preserve independent textured canopy surfaces where possible; target a
# bounded geometry budget for the actual scanned trunk and leaf geometry.
for o in meshes:
 bpy.ops.object.select_all(action="DESELECT");o.select_set(True);bpy.context.view_layer.objects.active=o
 before=len(o.data.loop_triangles)
 budget=max(250,round(18000*before/total))
 if before>budget:
  mod=o.modifiers.new("Game_lod","DECIMATE");mod.ratio=budget/before
  bpy.ops.object.modifier_apply(modifier=mod.name)
 o.data.calc_loop_triangles();stats[o.name]=len(o.data.loop_triangles)
 # Apply world transforms without discarding the source hierarchy.
 matrix=o.matrix_world.copy();o.parent=None;o.matrix_world=matrix
 bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
bpy.ops.object.select_all(action="DESELECT")
for o in meshes:o.select_set(True)
bpy.context.view_layer.objects.active=meshes[0]
if len(meshes)>1:bpy.ops.object.join()
o=bpy.context.object;o.name="IslandTree02_Optimized"
minz=min(v.co.z for v in o.data.vertices);maxz=max(v.co.z for v in o.data.vertices)
root=[v.co for v in o.data.vertices if v.co.z<minz+(maxz-minz)*.065]
x=sum(v.x for v in root)/len(root);y=sum(v.y for v in root)/len(root)
factor=5.8/(maxz-minz)
for v in o.data.vertices:v.co=Vector((v.co.x-x,v.co.y-y,v.co.z-minz))*factor
for other in list(bpy.context.scene.objects):
 if other!=o:bpy.data.objects.remove(other,do_unlink=True)
o.data.calc_loop_triangles();n=len(o.data.loop_triangles)
assert n<=21000,(n,stats)
bpy.ops.file.pack_all()
bpy.ops.export_scene.gltf(filepath=str(out/"tree_hero.glb"),export_format="GLB",export_yup=True,export_apply=True)
(out/"tree-stats.json").write_text(json.dumps({"source_triangles":total,"optimized_triangles":n,"height_m":5.8,"parts":stats},indent=2)+"\n")
(out/"tree-source-lock.json").write_text(Path("/tmp/island-tree-02/source-lock.json").read_text())
print("TREE_OPTIMIZED_TRIANGLES",n)
