extends SceneTree
## INT-C01: actual game scene, character motor and collision shapes. Only the
## initial test placement is artificial; no position assignment while walking.
const Grid=preload("res://scripts/open_world/core/chunk_coordinates.gd")
const Store=preload("res://scripts/open_world/persistence/save_store.gd")
const SAVE="user://continuous_house_play_test.sav"
const SITE := "building:-1:0:3"
const InputProjection = preload("res://scripts/open_world/exploration_input.gd")
var scene: Node3D
var failures: int = 0
var checks: int = 0
var output: String = ""
var max_step: float = 0.0
var final_only: bool = false
func _initialize():
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--output="): output=arg.trim_prefix("--output=")
  if arg=="--final-only": final_only=true
 call_deferred("run")
func check(ok:bool,label:String):
 checks+=1
 print("CHECK ","PASS " if ok else "FAIL ",label)
 if not ok: failures+=1;push_error("FAIL: "+label)
func shot(label:String):
 if output.is_empty() or DisplayServer.get_name()=="headless": return
 if final_only and label!="03-live-upper-pursuit": return
 RenderingServer.render_loop_enabled=true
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
 if not output.is_empty(): DirAccess.make_dir_recursive_absolute(output)
 scene=load("res://scenes/open_world_exploration.tscn").instantiate()
 scene.world_seed=194
 scene.continuous_green_enabled=true
 scene.continuous_vertical_enabled=true
 root.add_child(scene)
 var start:int=Time.get_ticks_msec()
 while scene.preparing and Time.get_ticks_msec()-start<120000:await process_frame
 if scene.preparing:push_error("FAIL warmup");quit(1);return
 scene.set_physics_process(false)
 scene.set_process(false)
 if final_only: RenderingServer.render_loop_enabled=false
 scene.select_quality(2)
 scene.mobile_controls=true
 scene.touch.set_active(true)
 scene.global_sim.clock.seconds=200
 var data:Dictionary=scene.humans.supplies.active[SITE]
 var home:Node3D
 for node in scene.presenter.presented[data.cell].get_children():
  if node.get_meta("building_id","")==SITE:home=node;break
 if not is_instance_valid(home):push_error("FAIL missing home");quit(1);return
 var at:Vector3=home.to_global(Vector3(0,0,6.05))
 var world_pos:Vector2=scene.presenter.origin.to_world(Vector2(at.x,at.z))
 at.y=scene.presenter.field.height_at(world_pos.x,world_pos.y)+.12
 scene.player.position=at
 scene.player.reset_physics_interpolation()
 scene.player.velocity=Vector3.ZERO
 scene.player.motion.reset()
 scene.survival.interiors.doors[SITE]="open"
 scene.prepare_continuous_house(world_pos)
 check(is_instance_valid(scene.continuous_stairs),"physical stair built")
 if not is_instance_valid(scene.continuous_stairs):quit(1);return
 var stairs=scene.continuous_stairs
 var upper:Node3D=scene.continuous_upper
 check(is_equal_approx(upper.position.y,stairs.RISE),"upper floor at metric elevation")
 check(upper.get_parent()==scene.continuous_room,"same house hierarchy")
 check(not upper.visible,"upper floor hidden before entry")
 scene.hud_clock=1.0;scene.update_view(false);look()
 scene.set_physics_process(true)
 await go(home,Vector2(0,3.0))
 check(scene.continuous_active,"continuous doorway entry")
 check(scene.interior_floor==0 and not upper.visible,"ground view masks upper floor")
 await go(home,Vector2(0,3.55))
 await go(home,Vector2(stairs.X,3.55))
 await go(home,Vector2(stairs.X,2.0))
 var mid:Vector3=home.to_local(scene.player.position)
 check(mid.y>0.4 and mid.y<stairs.RISE,"player climbs slope physically")
 scene.set_physics_process(false);look();await shot("01-stair-ascent");scene.set_physics_process(true)
 await go(home,Vector2(stairs.X,-2.30))
 var top:Vector3=home.to_local(scene.player.position)
 check(absf(top.y-stairs.RISE)<.18,"player supported by upper slab")
 check(scene.interior_floor==1 and scene.interior==upper,"active floor switches by elevation")
 check(upper.visible and scene.presenter.visible,"upper cutaway and outside visible")
 check(scene.interior_fade.color.a<.01,"no fade on ascent")
 check(scene.floor_cache.size()==2,"both floor instances retained")
 check(is_instance_valid(stairs.original_ceiling) and stairs.original_ceiling.disabled,"legacy ceiling collider replaced in pilot only")
 check(not scene.continuous_upper_encounter.routes.free_point(Vector2(stairs.X,0.0)),"upper routing excludes the opening")
 scene.set_physics_process(false);look();await shot("02-upper-floor");scene.set_physics_process(true)
 await go(home,Vector2(-0.6,-2.30))
 await go(home,Vector2(-0.9,-1.40))
 # Only the initial outdoor NPC placement is controlled; the full gameplay
 # physics loop routes it through the door, up the staircase and onto the slab.
 scene.humans.active.clear()
 var portal=scene.continuous_portal
 var ai=scene.continuous_vertical_ai
 var enc=portal.encounter
 var target_enc=scene.continuous_upper_encounter
 var cell:Vector2i=Grid.cell_at(portal.world_at(portal.exit))
 var population:Dictionary=scene.world.active[cell].zombies
 if population.is_empty():
  for source in scene.world.active:
   var roster:Dictionary=scene.world.active[source].zombies
   if roster.is_empty():continue
   var existing:String=roster.keys()[0];population[existing]=roster[existing];roster.erase(existing);break
 if population.is_empty():push_error("FAIL no real zombie");quit(1);return
 var zid:String=population.keys()[0]
 var z:Dictionary=population[zid]
 z.position=portal.world_at(Vector2(0,7.8));z.target=data.position;z.memory=8.0
 var crossed:bool=false
 var rose:bool=false
 for i in range(1100):
  if i%30==0:scene.world.noise.report_player(data.position,"melee")
  await physics_frame
  if enc.members.has(zid):
   crossed=true
   if ai.position3(0,enc.members[zid]).y>0.50:rose=true
  if target_enc.members.has(zid):break
 print("LIVE ",crossed," ",rose," ",target_enc.members.has(zid)," player ",home.to_local(scene.player.position)," trip ",ai.trip," outdoor ",portal.local_at(z.position))
 check(crossed,"outdoor zombie physically admitted by gameplay loop")
 check(rose,"zombie climbs actual stair in normal physics loop")
 check(target_enc.members.has(zid),"zombie pursues player onto upper floor in normal gameplay")
 # Continue the real simulation so both actors leave the landing in view.
 for i in range(35):await physics_frame
 scene.set_physics_process(false);look();await shot("03-live-upper-pursuit")
 print("C03_LIVE ",JSON.stringify({"checks":checks,"failures":failures,"transfers":ai.transfers,"max_player_step":max_step}))
 scene.queue_free();for i in range(10):await process_frame
 quit(0 if failures==0 else 1)
