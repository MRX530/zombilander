extends SceneTree
## Place external candidates on an existing regional parcel for comparison only.
## One-piece shells are not approved for continuous interiors.
const KEYS=["coastal_zinc","urban_concrete","urban_villa","small_house"]
var output:String=""
func _initialize():
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--output="):output=arg.trim_prefix("--output=")
 call_deferred("run")
func shot(name_value:String)->bool:
 for i in range(4):await process_frame
 await RenderingServer.frame_post_draw
 return root.get_texture().get_image().save_png(output.path_join(name_value+".png"))==OK
func run():
 root.size=Vector2i(960,540)
 DirAccess.make_dir_recursive_absolute(output)
 var scene=load("res://scenes/open_world_exploration.tscn").instantiate()
 root.add_child(scene)
 var start:int=Time.get_ticks_msec()
 while scene.preparing and Time.get_ticks_msec()-start<120000:await process_frame
 if scene.preparing:quit(1);return
 scene.set_process(false);scene.set_physics_process(false)
 scene.select_quality(2)
 scene.presenter.prediction.enabled=false
 var lot:Dictionary={}
 for x in range(4,10):
  for y in range(-4,5):
   for b in scene.world.generate(Vector2i(x,y)).buildings:
    if b.kind=="house" and not b.get("scale_v3",false) and b.footprint.x>=5.5 and b.footprint.y>=5.5:
     lot=b;break
   if not lot.is_empty():break
  if not lot.is_empty():break
 if lot.is_empty():quit(1);return
 var at:Vector2=lot.position+lot.facing*(maxf(lot.footprint.x,lot.footprint.y)*.5+2.0)
 for i in range(30):
  scene.presenter.sync_at(at,25)
  if scene.presenter.presented.size()==scene.world.expected_chunks(at):break
  await process_frame
 if scene.presenter.presented.size()!=scene.world.expected_chunks(at):quit(1);return
 var home:Node3D
 for child in scene.presenter.presented[lot.cell].get_children():
  if child.get_meta("building_id","")==lot.id:home=child;break
 if not is_instance_valid(home):quit(1);return
 var local:Vector2=scene.presenter.origin.to_local(at)
 scene.player.position=Vector3(local.x,scene.presenter.field.height_at(at.x,at.y)+.15,local.y)
 scene.camera_visibility.clear()
 scene.global_sim.clock.seconds=200
 scene.hud_clock=1.0;scene.update_view(false)
 scene.camera.position=scene.player.position+Vector3(13,15.5,13)
 scene.camera.look_at(scene.player.position+Vector3.UP*.5)
 scene.camera.size=18.5
 var ok:bool=await shot("00-regional-r2")
 home.hide()
 for key in KEYS:
  var doc:=GLTFDocument.new()
  var state:=GLTFState.new()
  var path:String=ProjectSettings.globalize_path("res://build/housing-r2/models/"+key+".glb")
  if doc.append_from_file(path,state)!=OK:push_error("FAIL candidate import "+key);quit(1);return
  var model:Node3D=doc.generate_scene(state)
  var anchor:=Node3D.new()
  home.get_parent().add_child(anchor)
  anchor.global_position=home.global_position
  anchor.rotation.y=atan2(lot.facing.x,lot.facing.y)
  anchor.add_child(model)
  var bounds:=AABB()
  var first:bool=true
  for node in model.find_children("*","MeshInstance3D",true,false):
   var mesh_node:=node as MeshInstance3D
   var aabb:AABB=anchor.global_transform.affine_inverse()*mesh_node.global_transform*mesh_node.get_aabb()
   bounds=aabb if first else bounds.merge(aabb)
   first=false
  if first or bounds.size.length()<.01:push_error("FAIL empty candidate "+key);quit(1);return
  var size:Vector2=lot.footprint
  if absf(lot.facing.x)>.5:size=Vector2(size.y,size.x)
  var scale_factor:float=minf(size.x/bounds.size.x,size.y/bounds.size.z)
  model.scale*=scale_factor
  model.position-=Vector3(bounds.get_center().x,bounds.position.y,bounds.get_center().z)*scale_factor
  print("CANDIDATE ",key," scale ",scale_factor," bounds ",bounds.size*scale_factor)
  ok=(await shot(key)) and ok
  anchor.queue_free()
  await process_frame
 home.show()
 scene.queue_free()
 for i in range(5):await process_frame
 quit(0 if ok else 1)
