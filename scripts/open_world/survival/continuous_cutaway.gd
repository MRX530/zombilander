extends RefCounted
## INT-C01: derive a visual cutaway from the authored R15 meshes without
## changing the asset files or the structural collision shapes.

# The original approved mesh has a baked open leaf, panels and a handle.
# Remove exactly that region from those three authored material batches so the
# live door (with its state and collision) is the only door shown.
const TILE_WALLS := ["SandStucco","LimeTrim","TerracottaTrim","FoundationTrim","Shutters","ForgedGrilles","RecessedGlass","SpalledBrick","MasonryBacking","FrontSpallMortar","FrontSpallBricks","WindowLintelBevel","ShutterHardware","SplinteredShutter"]
const TILE_ROOF := ["ClayTiles","HipRidgeCaps","RoofFascia","TerracottaGutter","ExposedBattens","RoofDeck","EntryCanopy","CanopyBrackets"]

static func shell_nodes(home: Node3D) -> Array[Node3D]:
 var nodes: Array[Node3D]=[]
 if home.has_node("CasaDosPlantas"):
  nodes.append(home.get_node("CasaDosPlantas"))
 elif home.has_node("CasaTejas"):
  var tile=home.get_node("CasaTejas")
  for node in tile.get_children():
   if node is MeshInstance3D and str(node.name) in TILE_WALLS+TILE_ROOF: nodes.append(node)
 else:
  var model=home.get_node("CasaModelo")
  nodes.append(model.get_node("Architecture"))
  for node in model.get_node("PropertyAbandonment").get_children():
   if node is Node3D and (str(node.name).begins_with("Roof") or str(node.name) in ["DamagedGallery","WindowRecess","GlassShards","BoardedWindow","Hardware"]): nodes.append(node)
 return nodes

static func baked_leaf(point: Vector3,mesh_name: String,tile: bool=false) -> bool:
 if tile:
  return mesh_name in ["Shutters","ForgedGrilles"] and point.x>-.50 and point.x<-.28 and point.z>3.04 and point.z<3.93 and point.y>=0 and point.y<2.12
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
  var indices: PackedInt32Array=arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
  if indices.is_empty():
   for i in range(vertices.size()): indices.append(i)
  var kept:=PackedInt32Array()
  for i in range(0,indices.size(),3):
   var center:Vector3=transform*((vertices[indices[i]]+vertices[indices[i+1]]+vertices[indices[i+2]])/3.0)
   var reject:bool=baked_leaf(center,str(node.name),home.has_node("CasaTejas"))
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
 if home.has_node("CasaDosPlantas"): return build_two_storey(home,room,near)
 var tile:bool=home.has_node("CasaTejas")
 var meshes:Array[Node]=[]
 if tile:
  for child in home.get_node("CasaTejas").get_children():
   if child is MeshInstance3D and str(child.name) in TILE_WALLS: meshes.append(child)
 else: meshes=home.get_node("CasaModelo/Architecture").find_children("*","MeshInstance3D",true,false)
 var cutaway:=Node3D.new()
 cutaway.name="AuthoredFarFacades"
 room.add_child(cutaway)
 var originals:Dictionary={}
 var removed:int=0
 for item in meshes:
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
  if not (name_value in ["Shutters","ForgedGrilles"] if tile else (name_value.begins_with("08_") or name_value.begins_with("02_") or name_value.begins_with("09_"))): continue
  var exterior:Dictionary=filtered_mesh(node,home,near,false)
  if exterior.removed==0 or exterior.mesh.get_surface_count()==0: continue
  var material_overrides:Array[Material]=[]
  for i in range(node.mesh.get_surface_count()): material_overrides.append(node.get_surface_override_material(i))
  originals[node]={"mesh":node.mesh,"overrides":material_overrides}
  removed+=int(exterior.removed)
  apply_mesh(node,exterior.mesh,exterior.overrides)
 cutaway.hide()
 return {"node":cutaway,"originals":originals,"removed":removed}

static func build_two_storey(home: Node3D,room: Node3D,near: Vector3) -> Dictionary:
 var shell: Node3D=home.get_node("CasaDosPlantas")
 var cutaway:=Node3D.new()
 cutaway.name="AuthoredFarFacades"
 room.add_child(cutaway)
 var originals: Dictionary={}
 for mesh in shell.find_children("*","MeshInstance3D",true,false):
  if mesh.get_meta("c06_door_leaf",false):
   originals[mesh]={"visible":mesh.visible}
   mesh.hide()
 for group in shell.get_children():
  if not group.has_meta("c06_floor"): continue
  var normal: Vector3=group.get_meta("c06_normal")
  if normal.dot(near)>0.1: continue
  var clone:=group.duplicate() as Node3D
  cutaway.add_child(clone,true)
  clone.global_transform=group.global_transform
  clone.visible=int(group.get_meta("c06_floor"))==0
 cutaway.hide()
 return {"node":cutaway,"originals":originals,"removed":originals.size()}

static func select_floor(context: Dictionary,floor_id: int) -> void:
 var node: Node3D=context.get("node")
 if not is_instance_valid(node): return
 for child in node.get_children():
  if child.has_meta("c06_floor"): child.visible=int(child.get_meta("c06_floor"))==floor_id

static func restore(originals:Dictionary) -> void:
 for node in originals:
  if not is_instance_valid(node): continue
  if originals[node].has("visible"): node.visible=originals[node].visible
  else: apply_mesh(node,originals[node].mesh,originals[node].overrides)
