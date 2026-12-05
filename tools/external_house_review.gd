extends SceneTree
# Review-only scene injection. Never registered as a world lot or saved.
const HouseModel=preload("res://scripts/open_world/terrain/house_model.gd")
const Yard=preload("res://scripts/open_world/terrain/yard_dressing.gd")
const Finish=preload("res://scripts/open_world/terrain/external_house_finish.gd")
const ASSET="res://assets/models/external_trial/boarded-up-house.glb"
var output:String="/tmp/c1"
var scene:Node3D
var failures:int=0
func _initialize()->void:
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--output="):output=arg.trim_prefix("--output=")
 call_deferred("run")
func fail(reason:String)->void:
 push_error("FAIL: "+reason)
 quit(1)
func safe_plot(p:Vector2,extent:Vector2)->bool:
 var rect:=Rect2(p-extent*.5,extent).grow(.8)
 var cell:=Vector2i(floori(p.x/32.0),floori(p.y/32.0))
 if not scene.presenter.presented.has(cell):return false
 var parcel:=Rect2(Vector2(cell)*32.0,Vector2.ONE*32.0).grow(-.2)
 if not parcel.encloses(rect):return false
 var low:float=INF
 var high:float=-INF
 for x in range(5):
  for z in range(5):
   var at:Vector2=rect.position+rect.size*Vector2(x/4.0,z/4.0)
   if scene.presenter.roads.reserved(at.x,at.y,.6):return false
   var y:float=Yard.surface_height(scene.presenter.field,at)
   low=minf(low,y);high=maxf(high,y)
 if high-low>.45:return false
 for data in scene.world.active.values():
  for lot in data.buildings:
   if rect.intersects(Rect2(lot.position-lot.footprint*.5,lot.footprint).grow(2.0)):return false
 for chunk in scene.presenter.presented.values():
  for solid in chunk.get_meta("town_solids",[]):
   if rect.intersects(solid):return false
  for tree in chunk.get_meta("art_trees",[]):
   if rect.grow(.8).has_point(tree.position):return false
  for prop in chunk.get_meta("roadside_props",[]):
   if rect.intersects(prop.rect):return false
  for yard in chunk.get_meta("residential_yards",[]):
   if rect.intersects(yard.rect):return false
 return true
func shot(label:String,p:Vector2,clock:float,zoom:float,focus:Node3D=null,other:Node3D=null)->void:
 var local:Vector2=scene.presenter.origin.to_local(p)
 scene.player.position=Vector3(local.x,scene.presenter.field.height_at(p.x,p.y)+.15,local.y)
 scene.global_sim.clock.seconds=clock
 scene.hud_clock=1.0
 scene.update_view(false)
 scene.camera_visibility.clear()
 scene.camera.position=scene.player.position+Vector3(13,15.5,13)
 scene.camera.look_at(scene.player.position+Vector3.UP*.5)
 scene.camera.size=zoom
 scene.camera_visibility.step(scene.camera,scene.player.position,scene.presenter.presented,1.0)
 for i in range(5):await process_frame
 for item in [focus,other]:
  if is_instance_valid(item) and not item.is_visible_in_tree():
   failures+=1
   push_error("FAIL: target hidden in "+label)
 await RenderingServer.frame_post_draw
 var img:Image=root.get_texture().get_image()
 if img==null or img.is_empty() or img.get_size()!=Vector2i(960,540) or img.save_png(output.path_join(label+".png"))!=OK:failures+=1
 print("C1_VIEW ",label," ",JSON.stringify({"draw_calls":Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),"primitives":Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),"zoom":zoom,"clock":clock}))
func run()->void:
 root.size=Vector2i(960,540)
 DirAccess.make_dir_recursive_absolute(output)
 if not ResourceLoader.exists(ASSET):fail("candidate GLB not imported");return
 var packed:PackedScene=load(ASSET)
 if packed==null:fail("candidate not a PackedScene");return
 scene=load("res://scenes/open_world_exploration.tscn").instantiate()
 scene.world_seed=194
 root.add_child(scene)
 var start:int=Time.get_ticks_msec()
 while scene.preparing and Time.get_ticks_msec()-start<120000:await process_frame
 if scene.preparing:fail("warmup");return
 scene.select_quality(2)
 scene.set_process(false)
 scene.set_physics_process(false)
 scene.presenter.prediction.enabled=false
 for i in range(40):
  scene.presenter.sync_at(Vector2(-8,25),25)
  if scene.presenter.presented.size()==scene.world.expected_chunks(Vector2(-8,25)):break
  await process_frame
 var green:Node3D
 for child in scene.presenter.presented[Vector2i(-1,0)].get_children():
  if child.get_meta("building_id","")==HouseModel.SITE:green=child;break
 if not is_instance_valid(green) or not green.has_node("CasaModelo"):fail("reference absent");return
 var model:Node3D=packed.instantiate()
 var anchor:=Node3D.new()
 anchor.name="C1ReviewOnly"
 scene.add_child(anchor)
 anchor.add_child(model)
 var bounds:=AABB()
 var meshes:int=0
 var surfaces:int=0
 var triangles:int=0
 var materials:Dictionary={}
 var textures:Dictionary={}
 for child in model.find_children("*","MeshInstance3D",true,false):
  var item:MeshInstance3D=child
  if item.mesh==null:continue
  var box:AABB=anchor.global_transform.affine_inverse()*item.global_transform*item.get_aabb()
  bounds=box if meshes==0 else bounds.merge(box)
  meshes+=1
  for i in range(item.mesh.get_surface_count()):
   var arrays:Array=item.mesh.surface_get_arrays(i)
   var indices=arrays[Mesh.ARRAY_INDEX]
   triangles+=int((arrays[Mesh.ARRAY_VERTEX].size() if indices==null or indices.is_empty() else indices.size())/3)
   surfaces+=1
   var mat:Material=item.get_active_material(i)
   if mat!=null:
    materials[mat.get_instance_id()]=true
    if mat is StandardMaterial3D:
     for tex in [mat.albedo_texture,mat.normal_texture,mat.roughness_texture,mat.metallic_texture]:
      if tex!=null:textures[tex.get_instance_id()]=true
 if meshes==0 or triangles==0:fail("no imported geometry");return
 print("C1_ASSET ",JSON.stringify({"triangles":triangles,"meshes":meshes,"surfaces":surfaces,"materials":materials.size(),"textures":textures.size(),"source_bounds":str(bounds)}))
 model.position=-Vector3(bounds.get_center().x,bounds.position.y,bounds.get_center().z)
 var gp:Vector2=scene.presenter.origin.to_world(Vector2(green.global_position.x,green.global_position.z))
 # Test at neighborhood scale first; never squeeze below a habitable height.
 # Limit the search to loaded chunks, preserving all parcel/solid/road checks.
 var best:=Vector2.INF
 var distance:float=INF
 var extent:=Vector2.ZERO
 var selected_scale:float=0.0
 for radius in [32,64,96]:
  for factor in [0.72,0.65,0.60]:
   var size:=Vector2(bounds.size.x,bounds.size.z)*float(factor)
   for x in range(-int(radius),int(radius)+1):
    for z in range(-int(radius),int(radius)+1):
     var p:Vector2=gp+Vector2(x,z)
     var d:float=p.distance_to(gp)
     if d<10.0 or d>=distance or d>float(radius):continue
     if safe_plot(p,size):best=p;distance=d;extent=size;selected_scale=float(factor)
   if best!=Vector2.INF:break
  if best!=Vector2.INF:break
 if best==Vector2.INF:fail("no safe review parcel at residential scale");return
 anchor.scale=Vector3.ONE*selected_scale
 print("C1_PLACEMENT ",JSON.stringify({"scale":selected_scale,"dimensions_m":[bounds.size.x*selected_scale,bounds.size.y*selected_scale,bounds.size.z*selected_scale],"distance_to_reference":distance,"world":str(best)}))
 var at:Vector2=scene.presenter.origin.to_local(best)
 anchor.position=Vector3(at.x,Yard.surface_height(scene.presenter.field,best),at.y)
 var view:Vector2=best+extent*.5+Vector2(1.2,1.2)
 anchor.hide()
 await shot("baseline-day",view,200,18.5)
 await shot("baseline-night",view,650,18.5)
 anchor.show()
 await shot("candidate-day",view,200,18.5,anchor)
 await shot("candidate-night",view,650,18.5,anchor)
 var changed:int=Finish.weather(model)
 if changed<2:fail("weathering did not match roof and wall materials");return
 var weeds:Node3D=Finish.yard(scene,best,extent)
 await shot("improved-day",view,200,18.5,anchor)
 await shot("improved-night",view,650,18.5,anchor)
 var joint:Vector2=(best+gp)*.5+Vector2(2,2)
 var joint_zoom:float=maxf(30.0,distance*1.2+14.0)
 await shot("together-day",joint,200,joint_zoom,anchor,green)
 await shot("together-night",joint,650,joint_zoom,anchor,green)
 await shot("reference-day",Vector2(-3,29.1),200,18.5,green)
 await shot("reference-night",Vector2(-3,29.1),650,18.5,green)
 print("C1_REVIEW ",JSON.stringify({"failures":failures,"candidate_world":str(best),"distance_to_reference":distance,"status":"review only"}))
 scene.queue_free()
 for i in range(6):await process_frame
 quit(0 if failures==0 else 1)
