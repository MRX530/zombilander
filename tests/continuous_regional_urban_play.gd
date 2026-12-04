extends SceneTree
## INT-C01: actual game scene, character motor and collision shapes. Only the
## initial test placement is artificial; no position assignment while walking.
const Store=preload("res://scripts/open_world/persistence/save_store.gd")
const SAVE="user://continuous_house_play_test.sav"
const Candidate=preload("res://scripts/open_world/terrain/house_two_storey_preview.gd")
var SITE:String=""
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
# Measure actual world travel, not the local coordinate jump during floating-origin recenter.
func world_player_position()->Vector3:
 var p:Vector3=scene.player.position
 var absolute:Vector2=scene.presenter.origin.to_world(Vector2(p.x,p.z))
 return Vector3(absolute.x,p.y,absolute.y)
func walk(world_direction:Vector3,frames:int):
 for i in range(frames):
  var old: Vector3=world_player_position()
  var axis := Vector2(world_direction.dot(scene.camera.global_basis.x),-world_direction.dot(scene.camera.global_basis.y))
  scene.touch.move_axis=axis.normalized() if axis.length()>0.01 else Vector2.ZERO
  await physics_frame
  max_step=maxf(max_step,old.distance_to(world_player_position()))
 scene.touch.move_axis=Vector2.ZERO
func go(home:Node3D,goal:Vector2,limit:int=240)->void:
 for i in range(limit):
  var p:Vector3=home.to_local(scene.player.position)
  var distance:Vector2=goal-Vector2(p.x,p.z)
  if distance.length()<0.12: break
  var old:Vector3=world_player_position()
  var world_direction:Vector3=home.global_basis*Vector3(distance.x,0,distance.y).normalized()
  var axis:=Vector2(world_direction.dot(scene.camera.global_basis.x),-world_direction.dot(scene.camera.global_basis.y))
  scene.touch.move_axis=axis.normalized()
  await physics_frame
  if i==limit-1:
   for j in range(scene.player.get_slide_collision_count()):
    var c=scene.player.get_slide_collision(j)
    print("BLOCK ",c.get_collider().get_path()," normal ",c.get_normal()," point ",home.to_local(c.get_position()))
  max_step=maxf(max_step,old.distance_to(world_player_position()))
 scene.touch.move_axis=Vector2.ZERO
 for i in range(12):await physics_frame
 for i in range(scene.player.get_slide_collision_count()):
  var c=scene.player.get_slide_collision(i)
  print("COLLIDER ",c.get_collider().get_path()," normal ",c.get_normal()," point ",home.to_local(c.get_position()))
 print("GO ",goal," -> ",home.to_local(scene.player.position)," floor ",scene.interior_floor)
func run():
 root.size=Vector2i(960,540)
 if not output.is_empty(): DirAccess.make_dir_recursive_absolute(output)
 scene=load("res://scenes/open_world_exploration.tscn").instantiate()
 scene.world_seed=194
 scene.continuous_green_enabled=true
 Candidate.enabled=true
 scene.continuous_vertical_enabled=false
 root.add_child(scene)
 var start:int=Time.get_ticks_msec()
 while scene.preparing and Time.get_ticks_msec()-start<120000:await process_frame
 if scene.preparing:push_error("FAIL warmup");quit(1);return
 scene.set_physics_process(false)
 scene.set_process(false)
 scene.select_quality(2)
 scene.mobile_controls=true
 scene.touch.set_active(true)
 scene.global_sim.clock.seconds=200
 scene.presenter.prediction.enabled=false
 var lot:Dictionary={}
 for x in range(-12,13):
  if not lot.is_empty():break
  for y in range(-12,13):
   if not lot.is_empty():break
   for b in scene.world.generate(Vector2i(x,y)).buildings:
    if b.get("regional_upper",false):
     lot=b;break
 if lot.is_empty():push_error("FAIL no eligible two-storey regional lot");quit(1);return
 SITE=lot.id
 for i in range(30):
  scene.presenter.sync_at(lot.position,25)
  if scene.presenter.presented.size()==scene.world.expected_chunks(lot.position):break
  await process_frame
 scene.humans.sync(scene.world,scene.presenter.presented)
 if not scene.humans.supplies.active.has(SITE):quit(1);return
 var data:Dictionary=scene.humans.supplies.active[SITE]
 var home:Node3D
 for node in scene.presenter.presented[data.cell].get_children():
  if node.get_meta("building_id","")==SITE:home=node;break
 if not is_instance_valid(home):push_error("FAIL missing home");quit(1);return
 var world_pos:Vector2=data.position+data.front*.60
 var local:Vector2=scene.presenter.origin.to_local(world_pos)
 var at:=Vector3(local.x,0,local.y)
 at.y=scene.presenter.field.height_at(world_pos.x,world_pos.y)+.12
 scene.player.position=at
 scene.player.reset_physics_interpolation()
 scene.player.velocity=Vector3.ZERO
 scene.player.motion.reset()
 scene.survival.interiors.doors[SITE]="open"
 scene.prepare_continuous_house(world_pos,SITE)
 check(is_instance_valid(scene.continuous_stairs),"physical stair built")
 if not is_instance_valid(scene.continuous_stairs):quit(1);return
 var old:CollisionShape3D
 for child in home.get_children():
  if child is StaticBody3D and child.get_meta("kind","")=="Building":old=child.get_child(0);break
 var room:Node3D=scene.continuous_room
 var stairs=scene.continuous_stairs
 var upper:Node3D=scene.continuous_upper
 check(is_equal_approx(upper.position.y,stairs.RISE),"upper floor at metric elevation")
 check(upper.get_parent()==scene.continuous_room,"same house hierarchy")
 check(not upper.visible,"upper floor hidden before entry")
 scene.hud_clock=1.0;scene.update_view(false);look()
 scene.set_physics_process(true)
 await go(room,Vector2(0,3.0))
 check(scene.continuous_active,"continuous doorway entry")
 check(scene.interior_floor==0 and not upper.visible,"ground view masks upper floor")
 await go(room,Vector2(0,3.55))
 await go(room,Vector2(stairs.X,3.55))
 await go(room,Vector2(stairs.X,2.0))
 var mid:Vector3=room.to_local(scene.player.position)
 check(mid.y>0.4 and mid.y<stairs.RISE,"player climbs slope physically")
 scene.set_physics_process(false);look();await shot("01-stair-ascent");scene.set_physics_process(true)
 await go(room,Vector2(stairs.X,-2.30))
 var top:Vector3=room.to_local(scene.player.position)
 check(absf(top.y-stairs.RISE)<.18,"player supported by upper slab")
 check(scene.interior_floor==1 and scene.interior==upper,"active floor switches by elevation")
 check(upper.visible and scene.presenter.visible,"upper cutaway and outside visible")
 check(scene.interior_fade.color.a<.01,"no fade on ascent")
 check(scene.floor_cache.size()==2,"both floor instances retained")
 check(is_instance_valid(old) and old.disabled,"regional solid block replaced with physical envelope")
 check(not home.get_node("RegionalHouseShell").visible,"upper exterior cut away")
 check(room.get_node("RegionalPhysicalEnvelope").get_child_count()>=10,"upper enclosure collision present")
 check(not scene.continuous_upper_encounter.routes.free_point(Vector2(stairs.X,0.0)),"upper routing excludes the opening")
 scene.set_physics_process(false);look();await shot("02-upper-floor");scene.set_physics_process(true)
 await go(room,Vector2(stairs.X,3.55))
 var down:Vector3=room.to_local(scene.player.position)
 check(absf(down.y)<.18,"descends to real ground floor")
 check(scene.interior_floor==0 and not upper.visible,"ground cutaway restored")
 await go(room,Vector2(0,3.55))
 await go(room,Vector2(0,room.room_depth*.5+1.50))
 check(not scene.continuous_active,"physical exit after descent")
 check(not upper.visible and not stairs.visible,"interiors concealed outside")
 check(home.get_node("RegionalHouseShell").visible,"two-storey exterior restored")
 var ceiling:CollisionShape3D=old
 scene.set_physics_process(false)
 scene.evict_distant_continuous(data.position+Vector2(40,0))
 for i in range(3):await process_frame
 check(is_instance_valid(ceiling) and not ceiling.disabled,"unload restores original roof collider")
 check(scene.interior_fade.color.a<.01,"no blackout")
 check(max_step<.22,"no teleport in physics frames")
 scene.set_physics_process(false);look();await shot("03-exit")
 print("R5_URBAN_STAIRS ",JSON.stringify({"checks":checks,"failures":failures,"max_step":max_step,"mid":str(mid),"top":str(top),"down":str(down)}))
 scene.queue_free()
 for i in range(10):await process_frame
 quit(0 if failures==0 else 1)
