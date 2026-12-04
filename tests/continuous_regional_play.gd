extends SceneTree
## INT-C01: actual game scene, character motor and collision shapes. Only the
## initial test placement is artificial; no position assignment while walking.
const Store=preload("res://scripts/open_world/persistence/save_store.gd")
const SAVE="user://continuous_house_play_test.sav"
const Candidate=preload("res://scripts/open_world/terrain/house_two_storey_preview.gd")
const SITE := "building:-2:0:0"
const InputProjection = preload("res://scripts/open_world/exploration_input.gd")
var scene: Node3D
var failures: int = 0
var checks: int = 0
var output: String = ""
var max_step: float = 0.0
func _initialize():
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--output="): output=arg.trim_prefix("--output=")
 call_deferred("run")
func check(ok:bool,label:String):
 checks+=1
 print("CHECK ","PASS " if ok else "FAIL ",label)
 if not ok: failures+=1;push_error("FAIL: "+label)
func shot(label:String):
 if output.is_empty() or DisplayServer.get_name()=="headless": return
 for i in range(3):await process_frame
 await RenderingServer.frame_post_draw
 check(root.get_texture().get_image().save_png(output.path_join(label+".png"))==OK,"capture "+label)
func look():
 scene.camera.position=scene.player.position+Vector3(13,15.5,13)
 scene.camera.look_at(scene.player.position+Vector3.UP*.5)
func walk(world_direction:Vector3,frames:int):
 for i in range(frames):
  var old: Vector3=scene.player.position
  var axis := Vector2(world_direction.dot(scene.camera.global_basis.x),-world_direction.dot(scene.camera.global_basis.y))
  scene.touch.move_axis=axis.normalized() if axis.length()>0.01 else Vector2.ZERO
  await physics_frame
  max_step=maxf(max_step,old.distance_to(scene.player.position))
 scene.touch.move_axis=Vector2.ZERO
func go(home:Node3D,goal:Vector2,limit:int=240)->void:
 for i in range(limit):
  var p:Vector3=home.to_local(scene.player.position)
  var distance:Vector2=goal-Vector2(p.x,p.z)
  if distance.length()<0.12: break
  var old:Vector3=scene.player.position
  var world_direction:Vector3=home.global_basis*Vector3(distance.x,0,distance.y).normalized()
  var axis:=Vector2(world_direction.dot(scene.camera.global_basis.x),-world_direction.dot(scene.camera.global_basis.y))
  scene.touch.move_axis=axis.normalized()
  await physics_frame
  if i==limit-1:
   for j in range(scene.player.get_slide_collision_count()):
    var c=scene.player.get_slide_collision(j)
    print("BLOCK ",c.get_collider().get_path()," normal ",c.get_normal()," point ",home.to_local(c.get_position()))
  max_step=maxf(max_step,old.distance_to(scene.player.position))
 scene.touch.move_axis=Vector2.ZERO
 for i in range(12):await physics_frame
 for i in range(scene.player.get_slide_collision_count()):
  var c=scene.player.get_slide_collision(i)
  print("COLLIDER ",c.get_collider().get_path()," normal ",c.get_normal()," point ",home.to_local(c.get_position()))
 print("GO ",goal," -> ",home.to_local(scene.player.position)," floor ",scene.interior_floor)
func run():
 root.size=Vector2i(960,540)
 if not output.is_empty():DirAccess.make_dir_recursive_absolute(output)
 scene=load("res://scenes/open_world_exploration.tscn").instantiate()
 root.add_child(scene)
 var start:int=Time.get_ticks_msec()
 while scene.preparing and Time.get_ticks_msec()-start<120000:await process_frame
 if scene.preparing:quit(1);return
 scene.set_physics_process(false);scene.set_process(false)
 scene.select_quality(2)
 scene.mobile_controls=true;scene.touch.set_active(true)
 scene.presenter.prediction.enabled=false
 var lot:Dictionary={}
 for x in range(4,10):
  for y in range(-4,5):
   for b in scene.world.generate(Vector2i(x,y)).buildings:
    if b.kind=="house" and not b.get("scale_v3",false) and not b.get("regional_upper",false) and b.footprint.x>=5.5 and b.footprint.y>=5.5:
     lot=b;break
   if not lot.is_empty():break
  if not lot.is_empty():break
 if lot.is_empty():push_error("FAIL no regional parcel");quit(1);return
 var site:String=lot.id
 for i in range(6):
  scene.presenter.sync_at(lot.position,25)
  await process_frame
 scene.humans.sync(scene.world,scene.presenter.presented)
 if not scene.humans.supplies.active.has(site):push_error("FAIL missing regional supply");quit(1);return
 var data:Dictionary=scene.humans.supplies.active[site]
 var home:Node3D
 for child in scene.presenter.presented[data.cell].get_children():
  if child.get_meta("building_id","")==site:home=child;break
 if not is_instance_valid(home):quit(1);return
 check(home.has_node("RegionalHouseShell"),"runtime regional shell")
 var old:CollisionShape3D
 for child in home.get_children():
  if child is StaticBody3D and child.get_meta("kind","")=="Building":old=child.get_child(0);break
 check(is_instance_valid(old) and not old.disabled,"distant solid envelope")
 var world_pos:Vector2=data.position+data.front*.6
 var local:Vector2=scene.presenter.origin.to_local(world_pos)
 scene.player.position=Vector3(local.x,scene.presenter.field.height_at(world_pos.x,world_pos.y)+.12,local.y)
 scene.player.reset_physics_interpolation()
 scene.player.velocity=Vector3.ZERO;scene.player.motion.reset()
 scene.survival.interiors.doors[site]="open"
 scene.prepare_continuous_house(world_pos,site)
 check(scene.continuous_site==site and is_instance_valid(scene.continuous_room),"regional continuous room prepared")
 if not is_instance_valid(scene.continuous_room):quit(1);return
 var room:Node3D=scene.continuous_room
 var edge:float=room.room_depth*.5
 for i in range(3):await physics_frame
 check(old.disabled,"solid block replaced only while prepared")
 check(room.has_node("RegionalPhysicalEnvelope"),"actual physical enclosure")
 check(not home.get_node("RegionalHouseShell/RegionalDoorLeaf").visible,"one live door")
 check(scene.continuous_cutaway.node.get_child_count()>0,"far facades retained")
 check(scene.continuous_stairs==null,"ordinary house single floor")
 scene.hud_clock=1.0;scene.update_view(false);look()
 scene.set_physics_process(true)
 await go(room,Vector2(0,edge-.75))
 check(scene.continuous_active and scene.interior_site==site,"physical entry without teleport")
 check(scene.presenter.visible and not home.get_node("RegionalHouseShell").visible,"world stays visible in interior")
 check(scene.interior_fade.color.a<.01,"no blackout")
 scene.set_physics_process(false);look();await shot("01-regional-interior");scene.set_physics_process(true)
 await go(room,Vector2(0,edge+1.40))
 check(not scene.continuous_active,"physical exit")
 check(home.get_node("RegionalHouseShell").visible,"exterior restored")
 check(max_step<.22,"continuous movement")
 scene.set_physics_process(false)
 scene.evict_distant_continuous(data.position+Vector2(40,0))
 for i in range(3):await process_frame
 check(not old.disabled,"solid exterior restored on eviction")
 check(home.get_node("RegionalHouseShell/RegionalDoorLeaf").visible,"baked door restored")
 print("C08_REGIONAL ",JSON.stringify({"checks":checks,"failures":failures,"site":site,"max_step":max_step}))
 scene.queue_free()
 for i in range(8):await process_frame
 quit(0 if failures==0 else 1)
