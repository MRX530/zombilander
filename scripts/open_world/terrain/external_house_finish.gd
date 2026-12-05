extends RefCounted
## Review-only weathering. Original source GLB and approved property remain untouched.
const Weather=preload("res://shaders/external_house_weather.gdshader")
static func weather(model:Node3D)->int:
 var changed:int=0
 for child in model.find_children("*","MeshInstance3D",true,false):
  var item:MeshInstance3D=child
  if item.mesh==null:continue
  for i in range(item.mesh.get_surface_count()):
   var source:Material=item.get_active_material(i)
   if not source is StandardMaterial3D:continue
   var mat:StandardMaterial3D=source
   if mat.albedo_texture==null or mat.normal_texture==null or mat.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED:continue
   var label:String=(mat.resource_name+" "+mat.albedo_texture.resource_path+" "+mat.albedo_texture.resource_name).to_lower()
   var roof:bool="shingle" in label or "roof" in label
   var wall:bool="siding" in label or "concrete" in label or "brick" in label or "stone" in label
   if not roof and not wall:continue
   var weathered:=ShaderMaterial.new()
   weathered.shader=Weather
   weathered.set_shader_parameter("base_tex",mat.albedo_texture)
   weathered.set_shader_parameter("normal_tex",mat.normal_texture)
   weathered.set_shader_parameter("base_tint",mat.albedo_color)
   weathered.set_shader_parameter("normal_strength",mat.normal_scale if mat.normal_enabled else 0.0)
   weathered.set_shader_parameter("role",1.0 if roof else 0.0)
   item.set_surface_override_material(i,weathered)
   changed+=1
   print("C1_WEATHER_SURFACE ",i," ",label," roof=",roof)
 return changed
static func yard(scene:Node3D,p:Vector2,extent:Vector2)->Node3D:
 var node:=MeshInstance3D.new()
 node.name="C1PerimeterWeeds"
 var st:=SurfaceTool.new()
 st.begin(Mesh.PRIMITIVE_TRIANGLES)
 var rng:=RandomNumberGenerator.new()
 rng.seed=194031
 var n:int=0
 for side in range(4):
  # Leave the front clear for the approach; only use the checked 0.8 m buffer.
  if side==0:continue
  var along:float=extent.x if side%2==0 else extent.y
  var across:float=extent.y if side%2==0 else extent.x
  var yaw:float=side*PI*.5
  for j in range(14):
   var c:=Vector2(lerpf(-along*.46,along*.46,float(j)/13.0),across*.5+.29).rotated(yaw)+p
   if scene.presenter.roads.reserved(c.x,c.y,.6):continue
   for k in range(rng.randi_range(4,8)):
    var world:Vector2=c+Vector2(rng.randf_range(-.13,.13),rng.randf_range(-.13,.13))
    var local:Vector2=scene.presenter.origin.to_local(world)
    var h:float=scene.presenter.field.height_at(world.x,world.y)+.025
    var v:=Vector3(local.x,h,local.y)
    var a:float=rng.randf_range(0,TAU)
    var axis:=Vector3(cos(a),0,sin(a))
    var tip:Vector3=v+Vector3.UP*rng.randf_range(.17,.37)+axis*.10
    var color:Color=Color("#646b43").lerp(Color("#88835b"),rng.randf())
    for q in [v-axis*.028,v+axis*.028,tip]:
     st.set_color(color)
     st.set_normal(Vector3.UP)
     st.add_vertex(q)
    n+=1
 if n>0:
  node.mesh=st.commit()
  var material:=StandardMaterial3D.new()
  material.vertex_color_use_as_albedo=true
  material.cull_mode=BaseMaterial3D.CULL_DISABLED
  material.roughness=1.0
  node.material_override=material
 scene.add_child(node)
 print("C1_YARD_TRIANGLES ",n)
 return node
