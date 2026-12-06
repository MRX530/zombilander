extends RefCounted
## Lossless extraction from approved authored GLB. Independent compact ArrayMesh
## pieces, shared cached material groups; no procedural substitutes.
const Catalog=preload("res://scripts/open_world/terrain/house_kit_catalog.gd")
const Architecture=preload("res://scripts/open_world/generation/building_architecture.gd")
static var enabled:bool=true
static var cache:Dictionary={}
# The fixed recipe uses immutable mesh resources; reuse the exact assembly.
static var assembled_cache:Dictionary={}
static func find_root(parents:Array[int],i:int)->int:
 var r:int=i
 while parents[r]!=r:r=parents[r]
 while parents[i]!=i:
  var next:int=parents[i];parents[i]=r;i=next
 return r
static func unite(parents:Array[int],a:int,b:int)->void:
 var ra:int=find_root(parents,a)
 var rb:int=find_root(parents,b)
 if ra!=rb:parents[rb]=ra
static func source_indices(arr:Array)->PackedInt32Array:
 var indices:=PackedInt32Array()
 if arr[Mesh.ARRAY_INDEX]!=null:indices=arr[Mesh.ARRAY_INDEX]
 if indices.is_empty():
  for i in range(arr[Mesh.ARRAY_VERTEX].size()):indices.append(i)
 return indices
static func classify(name_value:String,bounds:AABB,profile:Dictionary)->String:
 var p:Vector3=bounds.get_center()
 var _end:Vector3=bounds.end
 var half_w:float=profile.width*.5
 var half_d:float=profile.depth*.5
 var h:float=profile.wall_height
 if name_value.begins_with("12_") or (name_value.begins_with("13_") and p.y>=h):return "roof_tank"
 if p.y>=h-.018 and bounds.position.y>=h-.10:return "roof"
 if p.x< -half_w-.10 and absf(p.z)<half_d-.70 and (bounds.position.x< -half_w-.35 or name_value.begins_with("06_")):return "front_gallery"
 if name_value.begins_with("04_"):return "plinth"
 if name_value.begins_with("07_"):return "wear"
 if p.z>half_d-1.10 and absf(p.x)<.65 and p.y<2.2 and (name_value.begins_with("08_") or name_value.begins_with("09_") or name_value.begins_with("02_") or name_value.begins_with("03_")):return "door"
 if name_value.begins_with("01_") or name_value.begins_with("02_"):
  if bounds.size.y<1.0 and p.z< -half_d+.10 and absf(p.x)<.65:return "wear"
  if bounds.size.x>half_w and bounds.size.z>half_d:return "body_shell"
  if bounds.size.x<.50 and bounds.size.z<.50 and absf(p.x)>half_w-.40 and absf(p.z)>half_d-.40:return "body_corner"
  if absf(p.z)>half_d-.45 and bounds.size.z<.70:return "body_front" if p.z>0 else "body_rear"
  if absf(p.x)>half_w-.45 and bounds.size.x<.70:return "body_right" if p.x>0 else "body_left"
  return "body_shell"
 if name_value.begins_with("11_") or name_value.begins_with("09_") or name_value.begins_with("08_") or name_value.begins_with("03_"):
  if p.y>.80 and p.y<2.25 and (absf(p.z)>half_d-.40 or absf(p.x)>half_w-.40):return "windows"
 if name_value.begins_with("10_"):return "wear"
 if p.z>half_d-.30 or name_value.begins_with("13_"):return "front_trim"
 return "misc"
static func partition(mesh:Mesh,name_value:String,profile:Dictionary)->Dictionary:
 if cache.has(mesh):return cache[mesh]
 var surfaces:Array=[]
 var all_pieces:Array=[]
 var total:int=0
 for s in range(mesh.get_surface_count()):
  var source:Array=mesh.surface_get_arrays(s)
  var verts:PackedVector3Array=source[Mesh.ARRAY_VERTEX]
  var indices:PackedInt32Array=source_indices(source)
  var parents:Array[int]=[]
  parents.resize(verts.size())
  var weld:Dictionary={}
  for i in range(verts.size()):
   parents[i]=i
   var key:Vector3=verts[i].snapped(Vector3.ONE*.00001)
   if weld.has(key):unite(parents,i,int(weld[key]))
   else:weld[key]=i
  for t in range(0,indices.size(),3):
   unite(parents,indices[t],indices[t+1]);unite(parents,indices[t],indices[t+2])
  var bounds:Dictionary={}
  for i in range(verts.size()):
   var r:int=find_root(parents,i)
   if bounds.has(r):
    var a:AABB=bounds[r];bounds[r]=a.expand(verts[i])
   else:bounds[r]=AABB(verts[i],Vector3.ZERO)
  var buckets:Dictionary={}
  for t in range(0,indices.size(),3):
   var family:String=classify(name_value,bounds[find_root(parents,indices[t])],profile)
   if not buckets.has(family):buckets[family]=PackedInt32Array()
   var slots:PackedInt32Array=buckets[family]
   slots.append(t);slots.append(t+1);slots.append(t+2)
   buckets[family]=slots
  var parts:Array=[]
  for family in buckets:
   var slots:PackedInt32Array=buckets[family]
   var mapping:=PackedInt32Array()
   var local_indices:=PackedInt32Array()
   var lookup:Dictionary={}
   for slot in slots:
    var v:int=indices[slot]
    if not lookup.has(v):
     lookup[v]=mapping.size();mapping.append(v)
    local_indices.append(int(lookup[v]))
   var compact:Array=[]
   compact.resize(Mesh.ARRAY_MAX)
   for k in range(Mesh.ARRAY_MAX):
    if k==Mesh.ARRAY_INDEX or source[k]==null:continue
    var original=source[k]
    if original.is_empty():continue
    var stride:int=int(original.size()/verts.size())
    var target=original.duplicate()
    target.resize(mapping.size()*stride)
    for i in range(mapping.size()):
     for j in range(stride):target[i*stride+j]=original[mapping[i]*stride+j]
    compact[k]=target
   compact[Mesh.ARRAY_INDEX]=local_indices
   var piece:=ArrayMesh.new()
   piece.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,compact)
   piece.surface_set_material(0,mesh.surface_get_material(s))
   var data={"family":family,"mesh":piece,"origin":Vector3.ZERO,"aabb":piece.get_aabb(),"slots":slots,"vertex_map":mapping,"indices":local_indices,"surface":s,"source_name":name_value}
   parts.append(data);all_pieces.append(data)
  surfaces.append({"source":source,"indices":indices,"parts":parts,"material":mesh.surface_get_material(s),"format":mesh.surface_get_format(s)})
  total+=int(float(indices.size())/3.0)
 var result={"surfaces":surfaces,"pieces":all_pieces,"triangles":total}
 cache[mesh]=result
 return result
static func assemble(data:Dictionary,recipe:Dictionary)->ArrayMesh:
 var result:=ArrayMesh.new()
 for surface in data.surfaces:
  var original:PackedInt32Array=surface.indices
  var restored:=PackedInt32Array()
  restored.resize(original.size());restored.fill(-1)
  for piece in surface.parts:
   if not recipe.pieces.has(piece.family):continue
   var slots:PackedInt32Array=piece.slots
   var mapping:PackedInt32Array=piece.vertex_map
   # Indices of the independently extracted piece are mapped to their
   # original vertex slots, preserving face order and the source UV basis.
   var indices:PackedInt32Array=piece.indices
   for i in range(slots.size()):
    if restored[slots[i]]!=-1:push_error("Duplicate modular triangle slot");return null
    restored[slots[i]]=mapping[indices[i]]
  var kept:=PackedInt32Array()
  for i in range(0,restored.size(),3):
   if restored[i]>=0 and restored[i+1]>=0 and restored[i+2]>=0:
    kept.append(restored[i]);kept.append(restored[i+1]);kept.append(restored[i+2])
  if kept.is_empty():continue
  var arrays:Array=surface.source.duplicate()
  arrays[Mesh.ARRAY_INDEX]=kept
  result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
  result.surface_set_material(result.get_surface_count()-1,surface.material)
 return result
static func sockets(profile:Dictionary)->Dictionary:
 var w:float=profile.width*.5
 var d:float=profile.depth*.5
 return {"front":Vector3(0,0,d),"rear":Vector3(0,0,-d),"left":Vector3(-w,0,0),"right":Vector3(w,0,0),"roof":Vector3(0,profile.wall_height,0),"door":Vector3(0,profile.door.y*.5,d),"window_left":Vector3(-profile.window_offset,profile.window_y,d),"window_right":Vector3(profile.window_offset,profile.window_y,d)}
static func install(model:Node3D,lot:Dictionary)->bool:
 if not enabled:return true
 var profile:Dictionary=Architecture.describe(lot)
 var recipe:Dictionary=Catalog.FIXED.duplicate(true)
 var totals:Dictionary={}
 var triangles:int=0
 var groups:int=0
 var start:int=Time.get_ticks_usec()
 for node in model.get_node("Architecture").find_children("*","MeshInstance3D",true,false):
  if node.mesh==null:continue
  var data:Dictionary=partition(node.mesh,str(node.name),profile)
  var key:Array=[node.mesh,recipe.pieces.duplicate()]
  var assembled:ArrayMesh=assembled_cache.get(key)
  if assembled==null:
   assembled=assemble(data,recipe)
   if assembled==null:return false
   assembled_cache[key]=assembled
  for piece in data.pieces:
   totals[piece.family]=int(totals.get(piece.family,0))+1
  triangles+=data.triangles;groups+=1
  node.mesh=assembled
 model.set_meta("kit_recipe",recipe)
 model.set_meta("kit_sockets",sockets(profile))
 model.set_meta("kit_pieces",totals)
 model.set_meta("kit_triangles",triangles)
 model.set_meta("kit_groups",groups)
 model.set_meta("kit_build_ms",float(Time.get_ticks_usec()-start)/1000.0)
 return true
