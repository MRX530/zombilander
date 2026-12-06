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
 if home.has_node("RegionalHouseShell"):
  nodes.append(home.get_node("RegionalHouseShell"))
 elif home.has_node("CasaDosPlantas"):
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
 if home.has_node("RegionalHouseShell"): return build_regional(home,room,near)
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
  # C7 batches stay inside each copied elevation. Copy the exact local
  # visibility of original sources/batches; floor selection never toggles
  # individual geometry or modifies the shared immutable MultiMesh resource.
  for part in group.get_children():
   if not part.get_meta("c7_facade_source",false) and not part.get_meta("c7_facade_batch",false):continue
   var copy:Node3D=clone.get_node_or_null(NodePath(String(part.name)))
   if is_instance_valid(copy):copy.visible=part.visible
  clone.visible=int(group.get_meta("c06_floor"))==0
 cutaway.hide()
 return {"node":cutaway,"originals":originals,"removed":originals.size()}

static func select_floor(context: Dictionary,floor_id: int) -> void:
 var node: Node3D=context.get("node")
 if not is_instance_valid(node): return
 for child in node.get_children():
  if child.has_meta("c06_floor"): child.visible=int(child.get_meta("c06_floor"))==floor_id

static func regional_solid(body:StaticBody3D,at:Vector3,size:Vector3)->void:
 if minf(size.x,minf(size.y,size.z))<=.001:return
 var collider:=CollisionShape3D.new()
 var shape:=BoxShape3D.new()
 shape.size=size
 collider.shape=shape
 collider.position=at
 body.add_child(collider)

static func build_regional(home:Node3D,room:Node3D,near:Vector3)->Dictionary:
 var shell:Node3D=home.get_node("RegionalHouseShell")
 var originals:Dictionary={}
 var leaf:Node3D=shell.get_node("RegionalDoorLeaf")
 originals[leaf]={"visible":leaf.visible}
 leaf.hide()
 var w:float=room.room_width
 var d:float=room.room_depth
 var is_upper:bool=room.architecture.get("regional_upper",false)
 var h:float=3.10 if is_upper else float(room.architecture.height)
 var body:=StaticBody3D.new()
 body.name="RegionalPhysicalEnvelope"
 room.add_child(body)
 # Retain the original foundation volume, but replace the solid building
 # block with four full-height walls, a doorway and an overhead slab.
 var old:CollisionShape3D
 for child in home.get_children():
  if child is StaticBody3D and child.get_meta("kind","")=="Building":
   old=child.get_child(0) as CollisionShape3D
   break
 if is_instance_valid(old) and old.shape is BoxShape3D:
  var bottom:float=old.position.y+old.get_parent().position.y-old.shape.size.y*.5
  var foundation:float=maxf(.3,-bottom)
  regional_solid(body,Vector3(0,-foundation*.5,0),Vector3(w,foundation,d))
  originals[old]={"disabled":old.disabled}
  old.set_deferred("disabled",true)
 for side in [-1.0,1.0]:
  regional_solid(body,Vector3(side*(w*.5-.10),h*.5,0),Vector3(.20,h,d))
  var wing:float=(w-room.entrance_width)*.5
  regional_solid(body,Vector3(side*(room.entrance_width+wing)*.5,h*.5,d*.5-.10),Vector3(wing,h,.20))
 regional_solid(body,Vector3(0,h*.5,-d*.5+.10),Vector3(w,h,.20))
 regional_solid(body,Vector3(0,(h+room.entrance_height)*.5,d*.5-.10),Vector3(room.entrance_width,h-room.entrance_height,.20))
 if is_upper:
  var wall_top:float=5.92
  var upper_height:float=wall_top-h
  for side in [-1.0,1.0]:
   regional_solid(body,Vector3(side*(w*.5-.10),h+upper_height*.5,0),Vector3(.20,upper_height,d))
   regional_solid(body,Vector3(0,h+upper_height*.5,side*(d*.5-.10)),Vector3(w,upper_height,.20))
  regional_solid(body,Vector3(0,wall_top+.07,0),Vector3(w,.14,d))
 else:
  regional_solid(body,Vector3(0,h+.07,0),Vector3(w,.14,d))
 var node:=Node3D.new()
 node.name="AuthoredFarFacades"
 room.add_child(node)
 # CPU transforms avoid synchronous GPU readback. Copy only far wall
 # geometry, never roof, near walls or the now-live door.
 var batches:Array[Node]=shell.get_children()
 if is_upper:batches.append_array(shell.get_node("RegionalUpperShell").get_children())
 for batch in batches:
  if not batch is MultiMeshInstance3D or not batch.has_meta("regional_transforms"):continue
  var floor_id:int=1 if batch.get_parent()!=shell else 0
  var limit:float=5.92 if floor_id==1 else h
  var kept:Array[Transform3D]=[]
  var relative:Transform3D=room.global_transform.affine_inverse()*batch.global_transform
  for t in batch.get_meta("regional_transforms"):
   var local:Transform3D=relative*t
   var p:Vector3=local.origin
   if p.y>limit-.05:continue
   var normal:=Vector3.ZERO
   if absf(absf(p.x)-w*.5)<.30:normal=Vector3(signf(p.x),0,0)
   elif absf(absf(p.z)-d*.5)<.30:normal=Vector3(0,0,signf(p.z))
   if normal==Vector3.ZERO or normal.dot(near)>.1:continue
   kept.append(local)
  if kept.is_empty():continue
  var mm:=MultiMesh.new()
  mm.transform_format=MultiMesh.TRANSFORM_3D
  mm.mesh=batch.multimesh.mesh
  mm.instance_count=kept.size()
  for i in range(kept.size()):mm.set_instance_transform(i,kept[i])
  var clone:=MultiMeshInstance3D.new()
  clone.multimesh=mm
  clone.material_override=batch.material_override
  if is_upper:clone.set_meta("c06_floor",floor_id)
  clone.visible=floor_id==0
  node.add_child(clone)
 node.hide()
 return {"node":node,"originals":originals,"removed":1}

static func restore(originals:Dictionary) -> void:
 for node in originals:
  if not is_instance_valid(node): continue
  if originals[node].has("disabled"): node.set_deferred("disabled",originals[node].disabled)
  elif originals[node].has("visible"): node.visible=originals[node].visible
  else: apply_mesh(node,originals[node].mesh,originals[node].overrides)
