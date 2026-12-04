extends RefCounted
## INT-C01: derive a visual cutaway from the authored R15 meshes without
## changing the asset files or the structural collision shapes.

# The original approved mesh has a baked open leaf, panels and a handle.
# Remove exactly that region from those three authored material batches so the
# live door (with its state and collision) is the only door shown.
static func baked_leaf(point: Vector3,mesh_name: String) -> bool:
 if not (mesh_name.begins_with("08_") or mesh_name.begins_with("02_") or mesh_name.begins_with("09_")): return false
 return point.x>-.56 and point.x<-.33 and point.z>3.03 and point.z<4.01 and point.y>=0 and point.y<2.12

static func filtered_mesh(node: MeshInstance3D,home: Node3D,near: Vector3,cutaway: bool) -> Dictionary:
 var original: Mesh=node.mesh
 var transform: Transform3D=home.global_transform.affine_inverse()*node.global_transform
 var result := ArrayMesh.new()
 var overrides: Array[Material]=[]
 var removed: int=0
 for surface in range(original.get_surface_count()):
  var arrays: Array=original.surface_get_arrays(surface)
  var vertices: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
  var indices: PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
  if indices.is_empty():
   for i in range(vertices.size()): indices.append(i)
  var kept:=PackedInt32Array()
  for i in range(0,indices.size(),3):
   var center:Vector3=transform*((vertices[indices[i]]+vertices[indices[i+1]]+vertices[indices[i+2]])/3.0)
   var reject:bool=baked_leaf(center,str(node.name))
   if cutaway:
    reject=reject or center.y>=2.60 or center.x*signf(near.x)>2.72 or center.z*signf(near.z)>3.72
   if reject:
    removed+=1
    continue
   kept.append(indices[i]);kept.append(indices[i+1]);kept.append(indices[i+2])
  if kept.is_empty(): continue
  arrays[Mesh.ARRAY_INDEX]=kept
  result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
  result.surface_set_material(result.get_surface_count()-1,original.surface_get_material(surface))
  overrides.append(node.get_surface_override_material(surface))
 return {"mesh":result,"overrides":overrides,"removed":removed}

static func apply_mesh(node: MeshInstance3D,mesh: Mesh,overrides:Array) -> void:
 node.mesh=mesh
 for i in range(overrides.size()):
  if overrides[i]!=null: node.set_surface_override_material(i,overrides[i])

static func build(home:Node3D,room:Node3D,near:Vector3) -> Dictionary:
 var shell:Node3D=home.get_node("CasaModelo/Architecture")
 var cutaway:=Node3D.new()
 cutaway.name="AuthoredFarFacades"
 room.add_child(cutaway)
 var originals:Dictionary={}
 var removed:int=0
 for item in shell.find_children("*","MeshInstance3D",true,false):
  var node:=item as MeshInstance3D
  if node.mesh==null or not node.visible: continue
  var cut:Dictionary=filtered_mesh(node,home,near,true)
  if cut.mesh.get_surface_count()>0:
   var clone:=MeshInstance3D.new()
   clone.name=node.name
   cutaway.add_child(clone)
   clone.global_transform=node.global_transform
   clone.cast_shadow=node.cast_shadow
   apply_mesh(clone,cut.mesh,cut.overrides)
  var name_value:String=str(node.name)
  if not (name_value.begins_with("08_") or name_value.begins_with("02_") or name_value.begins_with("09_")): continue
  var exterior:Dictionary=filtered_mesh(node,home,near,false)
  if exterior.removed==0 or exterior.mesh.get_surface_count()==0: continue
  var material_overrides:Array[Material]=[]
  for i in range(node.mesh.get_surface_count()): material_overrides.append(node.get_surface_override_material(i))
  originals[node]={"mesh":node.mesh,"overrides":material_overrides}
  removed+=int(exterior.removed)
  apply_mesh(node,exterior.mesh,exterior.overrides)
 cutaway.hide()
 return {"node":cutaway,"originals":originals,"removed":removed}

static func restore(originals:Dictionary) -> void:
 for node in originals:
  if is_instance_valid(node): apply_mesh(node,originals[node].mesh,originals[node].overrides)
