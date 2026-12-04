extends SceneTree
## INT-C01: actual game scene, character motor and collision shapes. Only the
## initial test placement is artificial; no position assignment while walking.
const Store=preload("res://scripts/open_world/persistence/save_store.gd")
const SAVE="user://continuous_tile_play_test.sav"
const SITE := "building:-1:0:0"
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
func run():
 root.size=Vector2i(960,540)
 if not output.is_empty(): DirAccess.make_dir_recursive_absolute(output)
 scene=load("res://scenes/open_world_exploration.tscn").instantiate()
 scene.world_seed=194
 scene.continuous_green_enabled=true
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
 scene.survival.interiors.doors[SITE]="closed"
 scene.prepare_continuous_house(world_pos,SITE)
 check(is_instance_valid(scene.continuous_room),"interior prepared")
 if not is_instance_valid(scene.continuous_room):quit(1);return
 var room:Node3D=scene.continuous_room
 check(room.global_position.distance_to(home.global_position)<.001,"exact world anchor")
 check(room.global_basis.is_equal_approx(home.global_basis),"exact facade orientation")
 check(room.room_width==6 and room.room_depth==8,"actual footprint")
 check(scene.continuous_cutaway.removed>0,"baked door replaced without changing asset")
 var far_shell:Node3D=scene.continuous_cutaway.node
 check(far_shell.get_child_count()>0 and not far_shell.visible,"authored far facade variant prepared")
 var original_meshes:Dictionary=scene.continuous_cutaway.originals.duplicate()
 var solids:int=home.collision.get_child_count()
 check(scene.presenter.visible and home.get_node("CasaTejas/ClayTiles").visible,"outside remains visible")
 print("INITIAL ",home.to_local(scene.player.position)," home ",home.global_position," floor ",data.floor_y," front ",data.front," threshold ",data.threshold)
 scene.hud_clock=1.0;scene.update_view(false);look()
 await shot("01-exterior")
 var forward:Vector3=-home.global_basis.z.normalized()
 # Use actual scene physics and analog input, not scripted placement.
 scene.set_physics_process(true)
 await walk(forward,55)
 var closed:Vector3=home.to_local(scene.player.position)
 print("CLOSED ",closed)
 check(not scene.continuous_active,"closed door blocks entry")
 check(closed.z>3.7,"closed door retains player outside")
 scene.set_physics_process(false)
 scene.player.motion.reset();scene.player.velocity=Vector3.ZERO
 var pre:Vector3=scene.player.position
 var pos:Vector2=scene.presenter.origin.to_world(Vector2(pre.x,pre.z))
 check(scene.enter_interior(pos),"opening through existing interaction")
 check(scene.player.position.distance_to(pre)<.001,"opening never teleports player")
 check(room.entrance_state=="open","door state updated")
 await physics_frame
 scene.set_physics_process(true)
 await walk(forward,60)
 var indoor:Vector3=home.to_local(scene.player.position)
 print("INSIDE ",indoor," active ",scene.continuous_active)
 check(scene.continuous_active,"walking across threshold enters")
 check(is_instance_valid(scene.interior) and scene.interior==room,"same room instance")
 check(indoor.z<3.75 and absf(indoor.y)<.25,"player at real interior floor")
 check(scene.presenter.visible and scene.zombies.visible and scene.sun.visible,"exterior and sun still visible")
 check(not home.get_node("CasaTejas/ClayTiles").visible,"cutaway hides exterior shell only")
 check(far_shell.visible,"original far facades retained")
 check(not home.get_node("CasaTejas/EntryCanopy").visible,"gallery cannot cover living room")
 check(home.collision.get_child_count()==solids,"all approved structural collision shapes retained")
 check(scene.interior_direction(Vector2(forward.x,forward.z)).distance_to(Vector2.UP)<.001,"combat aim rotates into local room axes")
 check(scene.interior_fade.color.a<.01,"no blackout")
 scene.set_physics_process(false);look()
 await shot("02-interior")
 scene.set_physics_process(true)
 await walk(-forward,95)
 var outside:Vector3=home.to_local(scene.player.position)
 print("OUTSIDE ",outside," active ",scene.continuous_active," MAX_STEP ",max_step)
 check(not scene.continuous_active and not is_instance_valid(scene.interior),"walking out leaves interior")
 check(outside.z>4.4,"exit physically crosses same threshold")
 check(home.get_node("CasaTejas/ClayTiles").visible,"shell restored")
 check(not far_shell.visible and home.get_node("CasaTejas/EntryCanopy").visible,"roof and gallery restored")
 check(max_step<.25,"no teleport per physics frame")
 check(scene.survival.interiors.explored.has(SITE),"original site exploration retained")
 scene.set_physics_process(false);look()
 await shot("03-exit")
 var exit_world:Vector2=scene.presenter.origin.to_world(Vector2(scene.player.position.x,scene.player.position.z))
 scene.operate_door(SITE,"door_toggle",false)
 check(scene.survival.interiors.door(SITE)=="closed","outside can close same door")
 scene.save_store=Store.new(SAVE)
 check(scene.save_game(exit_world),"save accepts physical exit position")
 check(not scene.save_store.load_valid(scene.living_save).is_empty(),"saved state validates")
 var room_id:int=room.get_instance_id()
 scene.prepare_continuous_house(data.position+Vector2(20,0))
 await process_frame
 check(not is_instance_id_valid(room_id),"distance policy releases interior")
 for mesh_node in original_meshes:
  check(mesh_node.mesh==original_meshes[mesh_node].mesh,"original exterior mesh restored after release")
 scene.prepare_continuous_house(exit_world,SITE)
 check(is_instance_valid(scene.continuous_room) and scene.continuous_room.entrance_state=="closed","reloaded room restores door state")
 check(scene.survival.interiors.explored.has(SITE),"reloaded room preserves explored site")
 var green_id: String = "building:-1:0:3"
 var green: Dictionary = scene.humans.supplies.active[green_id]
 scene.prepare_continuous_house(green.position,green_id)
 await process_frame
 check(scene.continuous_site==green_id and is_instance_valid(scene.continuous_room),"switch to green without legacy scene")
 check(scene.survival.interiors.door(SITE)=="closed","independent tile door retained")
 check(home.get_node("CasaTejas/ClayTiles").visible,"tile roof restored while green prepared")
 check(home.get_node("CasaTejas/ServiceCourt").visible,"tile courtyard preserved")
 for suffix in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE+suffix))
 print("CONTINUOUS_TILE_PLAY ",JSON.stringify({"checks":checks,"failures":failures,"max_step":max_step,"closed":str(closed),"inside":str(indoor),"outside":str(outside)}))
 scene.queue_free()
 for i in range(10):await process_frame
 quit(0 if failures==0 else 1)
