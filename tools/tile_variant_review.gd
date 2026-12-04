extends SceneTree
const Tile=preload("res://scripts/open_world/terrain/house_tile_variant.gd")
var scene:Node3D
var output:String="/tmp/tile_review"
var before:bool=false
var failures:int=0
func _initialize():
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--output="):output=arg.trim_prefix("--output=")
  elif arg=="--before":before=true
 call_deferred("run")
func shot(label:String):
 for i in range(3):await process_frame
 await RenderingServer.frame_post_draw
 var im:Image=root.get_texture().get_image()
 if im==null or im.is_empty() or im.save_png(output.path_join(label+".png"))!=OK:failures+=1
 print("TILE_VIEW ",label," ",JSON.stringify({"primitives":Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),"draws":Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),"zoom":scene.camera.size}))
func focus(point:Vector3,zoom:float=18.5):
 var p:Vector2=scene.presenter.origin.to_world(Vector2(point.x,point.z))
 scene.player.position=Vector3(point.x,scene.presenter.field.height_at(p.x,p.y)+.15,point.z)
 scene.camera_visibility.clear()
 scene.camera.position=scene.player.position+Vector3(13,15.5,13)
 scene.camera.look_at(scene.player.position+Vector3.UP*.5)
 scene.camera.size=zoom
 scene.camera_visibility.step(scene.camera,scene.player.position,scene.presenter.presented,1.0)
func run():
 root.size=Vector2i(960,540);DirAccess.make_dir_recursive_absolute(output)
 Tile.enabled=not before
 scene=load("res://scenes/open_world_exploration.tscn").instantiate();scene.world_seed=194;root.add_child(scene)
 var start:int=Time.get_ticks_msec()
 while scene.preparing and Time.get_ticks_msec()-start<120000:await process_frame
 if scene.preparing:push_error("FAIL warmup");quit(1);return
 scene.select_quality(2);scene.set_process(false);scene.set_physics_process(false)
 var home:Node3D
 for child in scene.presenter.presented[Vector2i(-1,0)].get_children():
  if child.get_meta("building_id","")==Tile.SITE:home=child;break
 if not is_instance_valid(home):push_error("FAIL target");quit(1);return
 if not before and not home.has_node("CasaTejas"):push_error("FAIL variant missing");quit(1);return
 scene.global_sim.clock.seconds=200;scene.hud_clock=1.0;scene.update_view(false)
 focus(home.to_global(Vector3(4.55,0,4.95)))
 await shot("01-day")
 # Same angle, real camera, no editing. Detail is only a supporting view.
 scene.survival_hud.hide()
 var center:Vector3=home.global_position+Vector3(0,0,0.85)
 scene.camera.position=center+Vector3(13,15.5,13);scene.camera.look_at(center+Vector3.UP*.5);scene.camera.size=10.5
 await shot("02-detail")
 scene.survival_hud.show();focus(home.to_global(Vector3(3.70,0,1.95)))
 await shot("03-patio")
 print("TILE_REVIEW ",JSON.stringify({"before":before,"failures":failures,"chunks":scene.presenter.presented.size()}));scene.queue_free();for i in range(4):await process_frame
 quit(0 if failures==0 else 1)
