extends SceneTree
const Preview=preload("res://scripts/open_world/terrain/house_kit_preview.gd")
const Catalog=preload("res://scripts/open_world/terrain/house_kit_catalog.gd")
var output:String="/tmp/kit-b"
var original:bool=false
var scene:Node3D
var failures:int=0
func _initialize():
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--output="):output=arg.trim_prefix("--output=")
  elif arg=="--original":original=true
 call_deferred("run")
func shot(label:String,p:Vector2,clock:float,zoom:float=18.5,focus:Node3D=null)->void:
 var local:Vector2=scene.presenter.origin.to_local(p)
 scene.player.position=Vector3(local.x,scene.presenter.field.height_at(p.x,p.y)+.15,local.y)
 scene.global_sim.clock.seconds=clock;scene.hud_clock=1.0;scene.update_view(false)
 scene.camera_visibility.clear()
 scene.camera.position=scene.player.position+Vector3(13,15.5,13)
 scene.camera.look_at(scene.player.position+Vector3.UP*.5)
 scene.camera.size=zoom
 scene.camera_visibility.step(scene.camera,scene.player.position,scene.presenter.presented,1.0)
 for i in range(4):await process_frame
 if is_instance_valid(focus) and not focus.is_visible_in_tree():
  failures+=1;push_error("FAIL: target house hidden in capture "+label)
 await RenderingServer.frame_post_draw
 if root.get_texture().get_image().save_png(output.path_join(label+".png"))!=OK:failures+=1
 print("M8_B_VIEW ",label," ",JSON.stringify({"draw_calls":Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),"primitives":Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),"zoom":zoom}))
func run()->void:
 root.size=Vector2i(960,540);DirAccess.make_dir_recursive_absolute(output)
 Preview.enabled=not original
 scene=load("res://scenes/open_world_exploration.tscn").instantiate();scene.world_seed=194;root.add_child(scene)
 var start:int=Time.get_ticks_msec()
 while scene.preparing and Time.get_ticks_msec()-start<120000:await process_frame
 if scene.preparing:push_error("FAIL: warmup");quit(1);return
 print("M8_B_WARMUP ",JSON.stringify({"original":original,"ms":Time.get_ticks_msec()-start}))
 scene.select_quality(2);scene.set_process(false);scene.set_physics_process(false);scene.presenter.prediction.enabled=false
 for i in range(30):
  scene.presenter.sync_at(Vector2(-32,16),25)
  if scene.presenter.presented.size()==scene.world.expected_chunks(Vector2(-32,16)):break
  await process_frame
 var lots:Dictionary={}
 for cell in scene.presenter.presented:
  for lot in scene.world.active[cell].buildings:
   if Catalog.PREVIEW.has(lot.id):lots[lot.id]=lot
 if lots.size()!=3:push_error("FAIL: preview lots missing");quit(1);return
 for id in Catalog.PREVIEW:
  var lot:Dictionary=lots[id]
  var r:Dictionary=Catalog.PREVIEW[id]
  var focus:Node3D
  for child in scene.presenter.presented[lot.cell].get_children():
   if child.get_meta("building_id","")==id:focus=child;break
  if not is_instance_valid(focus) or (not original and not focus.has_node("HouseKitB")):
   failures+=1;push_error("FAIL: preview house not mounted "+id);continue
  # Stand outside the physical envelope on the camera-facing side. Keep
  # production camera direction, distance and cutaway; never force visibility.
  var point:Vector2=lot.position+Vector2(lot.footprint.x*.5+1.05,lot.footprint.y*.5+1.05)
  await shot(r.roof+"-day",point,200,18.5,focus)
  await shot(r.roof+"-night",point,650,18.5,focus)
 # Wider supporting view is labelled, not a substitute for the normal camera.
 await shot("three-together",Vector2(-32,16),200,46.0)
 await shot("street",Vector2(-31,15),200,30.0)
 print("M8_B_REVIEW ",JSON.stringify({"failures":failures,"original":original,"houses":lots.size()}))
 scene.queue_free()
 for i in range(6):await process_frame
 quit(0 if failures==0 else 1)
