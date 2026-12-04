extends RefCounted
## Dedicated zinc construction. Bounded cached mesh and material variants.
const Roofs=preload("res://scripts/open_world/terrain/residential_roofs.gd")
const Photo=preload("res://scripts/open_world/terrain/photographic_surfaces.gd")
const NAMES=["corrugated_shed","masonry_hip","mixed_offset","timber_cross"]
static var shed_meshes:Dictionary={}
static var finishes:Dictionary={}
static func finish(design:int,decay:int)->Material:
 var key:Vector2i=Vector2i(design,decay)
 if finishes.has(key):return finishes[key]
 var shader:=ShaderMaterial.new()
 shader.shader=preload("res://shaders/regional_zinc.gdshader")
 shader.set_shader_parameter("weathering",Photo.architecture_texture("metal","albedo"))
 shader.set_shader_parameter("tone",Color(["#777f79","#9a9d94","#747d7f","#948678"][design]))
 shader.set_shader_parameter("decay",.28+float(decay)*.19)
 finishes[key]=shader
 return shader
static func roof(size:Vector3,design:int,decay:int)->MeshInstance3D:
 if design!=0:
  return Roofs.roof(size,design)
 # Single pitch with actual corrugated slope, closed end walls and rafters.
 # The high rear edge stays over the footprint; the low front is the gutter.
 if not shed_meshes.has(size):
  var x:float=size.x*.5
  var z:float=size.z*.5
  var h:float=size.y-.035
  var a:=Vector3(-x,0,z)
  var b:=Vector3(x,0,z)
  var c:=Vector3(x,h,-z)
  var d:=Vector3(-x,h,-z)
  var sheets:=SurfaceTool.new()
  sheets.begin(Mesh.PRIMITIVE_TRIANGLES)
  sheets.set_material(finish(0,decay))
  Roofs.panel(sheets,a,b,c,d)
  Roofs.quad(sheets,Vector3(-x,0,-z),Vector3(x,0,-z),b,a,Vector3.DOWN)
  var mesh:ArrayMesh=sheets.commit()
  var ends:=SurfaceTool.new()
  ends.begin(Mesh.PRIMITIVE_TRIANGLES)
  ends.set_material(Photo.architecture("metal",Color("#777c73"),.8))
  Roofs.triangle(ends,a,d,Vector3(-x,0,-z),Vector3.LEFT)
  Roofs.triangle(ends,b,Vector3(x,0,-z),c,Vector3.RIGHT)
  Roofs.quad(ends,Vector3(-x,0,-z),d,c,Vector3(x,0,-z),Vector3.FORWARD)
  ends.commit(mesh)
  shed_meshes[size]=mesh
 var node:=MeshInstance3D.new()
 node.mesh=shed_meshes[size]
 node.set_meta("roof_style","zinc_shed")
 return node
