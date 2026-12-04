extends SceneTree
const Snapshot = preload("res://scripts/open_world/persistence/session_snapshot.gd")
const Residency = preload("res://scripts/open_world/survival/continuous_residency.gd")
var SITE:String=""
const Grid = preload("res://scripts/open_world/core/chunk_coordinates.gd")
var scene
var checks: int = 0
var failures: int = 0
var output: String = ""
func _initialize():
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--output="):output=arg.trim_prefix("--output=")
 call_deferred("run")
func check(ok:bool,label:String):
 checks+=1
 print("CHECK ","PASS " if ok else "FAIL ",label)
 if not ok:failures+=1;push_error("FAIL: "+label)
func shot(label:String):
 if output.is_empty() or DisplayServer.get_name()=="headless":return
 for i in range(3):await process_frame
 await RenderingServer.frame_post_draw
 check(root.get_texture().get_image().save_png(output.path_join(label+".png"))==OK,"capture "+label)
func run():
 root.size=Vector2i(960,540)
 if not output.is_empty():DirAccess.make_dir_recursive_absolute(output)
 scene=load("res://scenes/open_world_exploration.tscn").instantiate()
 scene.world_seed=194
 scene.continuous_green_enabled=true
 root.add_child(scene)
 var start:int=Time.get_ticks_msec()
 while scene.preparing and Time.get_ticks_msec()-start<120000:await process_frame
 if scene.preparing:quit(1);return
 scene.set_physics_process(false)
 scene.set_process(false)
 scene.select_quality(2)
 scene.global_sim.clock.seconds=200
 scene.presenter.prediction.enabled=false
 var lot:Dictionary={}
 for x in range(4,10):
  for y in range(-4,5):
   for b in scene.world.generate(Vector2i(x,y)).buildings:
    if b.kind=="house" and not b.get("scale_v3",false) and b.footprint.x>=5.5 and b.footprint.y>=5.5:
     lot=b;break
   if not lot.is_empty():break
  if not lot.is_empty():break
 if lot.is_empty():push_error("FAIL no regional parcel");quit(1);return
 SITE=lot.id
 for i in range(6):
  scene.presenter.sync_at(lot.position,25)
  await process_frame
 scene.humans.sync(scene.world,scene.presenter.presented)
 if not scene.humans.supplies.active.has(SITE):push_error("FAIL missing regional supply");quit(1);return
 var data:Dictionary=scene.humans.supplies.active[SITE]

 scene.survival.interiors.doors[SITE]="closed"
 scene.prepare_continuous_house(data.position,SITE)
 if scene.continuous_portal==null:push_error("FAIL no portal");quit(1);return
 var portal=scene.continuous_portal
 var room=scene.continuous_room
 var enc=portal.encounter
 var edge:float=room.room_depth*.5
 check(Residency.regional_site(SITE,194),"regional site verified by generator")
 var cell:Vector2i=Grid.cell_at(portal.world_at(portal.exit))
 var population:Dictionary=scene.world.active[cell].zombies
 if population.is_empty():
  for source in scene.world.active:
   var roster:Dictionary=scene.world.active[source].zombies
   if roster.is_empty():continue
   var existing:String=roster.keys()[0]
   population[existing]=roster[existing]
   roster.erase(existing)
   break
 if population.is_empty():push_error("FAIL no real zombie");quit(1);return
 var zid:String=population.keys()[0]
 var z:Dictionary=population[zid]
 var init=Vector2(0,edge+1.35)
 # One deterministic initial placement of a genuine existing identity.
 z.position=portal.world_at(init)
 z.target=z.position
 z.memory=5.0
 for id in population:
  if id!=zid:population[id].memory=0.0
 var player_at=Vector2(0,1.25)
 scene.player.position=room.to_global(Vector3(player_at.x,.12,player_at.y))
 scene.camera.position=scene.player.position+Vector3(13,15.5,13)
 scene.camera.look_at(scene.player.position+Vector3.UP*.5)
 scene.hud_clock=1.0;scene.update_view(false)
 portal.step(scene.world,scene.humans,SITE,player_at,.1)
 check(enc.members.is_empty(),"closed entrance denies admission")
 check(not enc.routes.clear(init,room.entry_point(),.3),"closed door blocks route")
 var blocked:Dictionary=enc.strike(scene.world,room,room.entry_point(),Vector2.DOWN,20.0,3.0)
 check(blocked.is_empty(),"no indoor hit through closed door")
 check(not enc.routes.free_point(Vector2(1,edge+.3)),"side wall cannot be bypassed")
 scene.operate_door(SITE,"door_toggle",false)
 check(room.entrance_state=="open","real door opened")
 scene.activate_continuous_house()
 check(scene.continuous_active,"player uses same physical room")
 portal.step(scene.world,scene.humans,SITE,player_at,.1)
 check(enc.members.has(zid),"real zombie admitted from outdoor ramp")
 if not enc.members.has(zid):quit(1);return
 check(enc.members[zid].position.distance_to(init)<.15,"admission starts at original position")
 check(enc.members[zid].node.position.y<0.0,"zombie on sloping ramp")
 var max_step:float=0.0
 var min_z:float=edge+1.35
 var prev:Vector2=enc.members[zid].position
 for i in range(150):
  scene.step_continuous_portal(1.0/60.0)
  if not enc.members.has(zid):break
  var at:Vector2=enc.members[zid].position
  max_step=maxf(max_step,at.distance_to(prev));prev=at;min_z=minf(min_z,at.y)
  if i==45:await shot("01-zombie-threshold")
 check(min_z<edge-.5,"zombie walks across physical threshold")
 check(max_step<.04,"zombie per-tick displacement bounded")
 check(enc.members.has(zid) and enc.reserved.has(zid) and population.has(zid),"one authoritative identity retained")
 await shot("02-zombie-inside")
 # Save and hibernate a real admitted actor at its exact current position.
 if not enc.members.has(zid):quit(1);return
 var saved_position:Vector2=enc.members[zid].position
 var saved_hp:float=z.hp
 var records:Dictionary=Residency.collect(SITE,scene.continuous_context(),scene.humans)
 check(records.has(zid),"live regional zombie serialized")
 var payload:Dictionary=Snapshot.capture(scene.world,scene.humans,scene.global_sim,scene.survival,data.position)
 Residency.write_snapshot(payload,records)
 var staged:Dictionary=Snapshot.stage(payload,scene.world.radius)
 check(not staged.is_empty() and staged.get("continuous_residency",{}).has(zid),"regional save accepted")
 var corrupt:Dictionary=payload.duplicate(true)
 corrupt.world.populations[cell][zid][Residency.KEY].site="building:999:999:0"
 check(Snapshot.stage(corrupt,scene.world.radius).is_empty(),"forged parcel rejected")
 var bad:Dictionary=records[zid].duplicate(true)
 bad.floor=1
 check(not Residency.valid(bad,194,scene.world.profile),"nonexistent regional upper floor rejected")
 scene.deactivate_continuous_house()
 scene.evict_distant_continuous(data.position+Vector2(40,0))
 await process_frame
 check(scene.residency.sleeping.has(zid),"occupied regional room hibernates")
 check(scene.reserved_on_floors(false).has(zid),"sleeping zombie excluded from exterior")
 scene.prepare_continuous_house(data.position,SITE)
 portal=scene.continuous_portal;room=scene.continuous_room;enc=portal.encounter
 check(enc.members.has(zid) and not scene.residency.sleeping.has(zid),"regional zombie reattached")
 if not enc.members.has(zid):quit(1);return
 check(enc.members[zid].position==saved_position and z.hp==saved_hp,"exact indoor coordinates and HP")
 scene.player.position=room.to_global(Vector3(player_at.x,.12,player_at.y))
 scene.activate_continuous_house()
 # Exit does not discard the encounter or teleport the infected.
 scene.player.position=room.to_global(Vector3(0,-.5,edge+2.3))
 scene.deactivate_continuous_house()
 check(scene.continuous_portal.encounter==enc and enc.members.has(zid),"player exit retains actors")
 for i in range(270):
  scene.step_continuous_portal(1.0/60.0)
  if not enc.members.has(zid):break
 check(not enc.members.has(zid) and not enc.reserved.has(zid),"zombie physically returns to outdoor simulation")
 check(portal.local_at(population[zid].position).y>edge+1.0,"outdoor identity released at actual exit")
 # Survivor enters independently, retreats, and hands back the same identity.
 var hid:String=""
 for id in scene.humans.active:
  if float(scene.humans.active[id].hp)>0 and str(scene.humans.active[id].get("sheltered_site",""))=="":hid=id;break
 if hid.is_empty():push_error("FAIL no real survivor");quit(1);return
 var h:Dictionary=scene.humans.active[hid]
 var original_human:Vector2=h.position
 h.position=portal.world_at(init);h.task="flee";h.goal=portal.world_at(Vector2(0,2));h.hp=100.0;h.fatigue=0.0;h.courage=0.1
 z.memory=0.0
 portal.retry[zid]=portal.clock+100.0
 portal.step(scene.world,scene.humans,SITE,Vector2(0,1.25),.1)
 check(enc.survivors.members.has(hid),"survivor admitted at actual ramp")
 if not enc.survivors.members.has(hid):quit(1);return
 check(enc.survivors.members[hid].position.distance_to(init)<.23,"survivor no admission teleport")
 var hm=enc.survivors.members[hid]
 var inner:float=init.y
 prev=hm.position
 for i in range(210):
  portal.step(scene.world,scene.humans,SITE,Vector2(2,2),1.0/60.0)
  if not enc.survivors.members.has(hid):break
  var at:Vector2=hm.position
  max_step=maxf(max_step,at.distance_to(prev));prev=at;inner=minf(inner,at.y)
  if inner<edge-.6:break
 print("SURVIVOR INNER ",inner," mode ",hm.mode," pos ",hm.position)
 check(inner<edge-.3,"survivor crosses threshold by walking")
 scene.player.position=room.to_global(Vector3(2,.12,2))
 scene.activate_continuous_house()
 scene.camera.position=scene.player.position+Vector3(13,15.5,13)
 scene.camera.look_at(scene.player.position+Vector3.UP*.5)
 await shot("03-survivor-inside")
 if enc.survivors.members.has(hid):
  hm.looted=true
  var hrecord:Dictionary=Residency.collect(SITE,scene.continuous_context(),scene.humans)
  check(hrecord.has(hid) and Residency.valid(hrecord[hid],194,scene.world.profile),"survivor regional record valid")
 scene.operate_door(SITE,"door_toggle",false)
 for i in range(180):portal.step(scene.world,scene.humans,SITE,Vector2(2,2),1.0/60.0)
 check(enc.survivors.members.has(hid),"closed door prevents survivor exit")
 scene.operate_door(SITE,"door_toggle",false)
 for i in range(330):
  portal.step(scene.world,scene.humans,SITE,Vector2(2,2),1.0/60.0)
  if not enc.survivors.members.has(hid):break
 check(not enc.survivors.members.has(hid) and scene.humans.active.has(hid),"survivor walks out, identity retained")
 check(portal.local_at(h.position).y>edge+1.0,"survivor released at actual exit")
 # The production outdoor population must find the same portal from a
 # distance; no admission call or movement assignment occurs after setup.
 portal.retry.erase(zid)
 h.position=original_human
 h.goal=original_human
 # Isolate the pursuit scenario from the survivor crossing just tested.
 var original_humans:Dictionary=scene.humans.active.duplicate()
 scene.humans.active.clear()
 var start_outer:Vector2=Vector2(0,edge+3.8)
 z.position=portal.world_at(start_outer);z.target=data.position;z.memory=8.0
 var at:Vector2=Vector2(0,1.25)
 scene.player.position=room.to_global(Vector3(at.x,.12,at.y))
 scene.activate_continuous_house()
 scene.player.velocity=Vector3.ZERO
 scene.player.motion.reset()
 scene.mobile_controls=true
 scene.touch.set_active(true)
 scene.touch.move_axis=Vector2.ZERO
 scene.set_physics_process(true)
 var approached:bool=false
 var crossed:bool=false
 for i in range(420):
  if i%30==0:scene.world.noise.report_player(data.position,"melee")
  await physics_frame
  if enc.members.has(zid):
   approached=true
   if enc.members[zid].position.y<edge-.3:
    crossed=true
    break
 scene.set_physics_process(false)
 print("AUTONOMOUS ",approached," ",crossed," local ",portal.local_at(z.position)," goal ",portal.local_at(z.target)," data goal ",portal.local_at(data.position)," mode ",z.get("mode")," memory ",z.memory," hp ",z.hp," scene hp ",scene.health)
 var actual:Vector2=z.position
 var route=scene.zombies.routes
 print("ROUTE blocked ",route.blocked_point(actual)," exit ",route.blocked_point(portal.world_at(portal.exit))," clear ",route.clear_line(actual,portal.world_at(portal.exit))," waypoint ",portal.local_at(route.waypoint(actual,portal.world_at(portal.exit),z)))
 for rect in route.nearby(actual,portal.world_at(portal.exit)):
  if route.segment_hits(actual,portal.world_at(portal.exit),rect):print("OBSTACLE ",portal.local_at(rect.position)," to ",portal.local_at(rect.end))
 check(approached,"outdoor simulation approaches and transfers the real zombie")
 check(crossed,"production scene physics carries zombie through doorway")
 if crossed:await shot("04-autonomous-entry")
 scene.humans.active.merge(original_humans)
 print("C08_NPC ",JSON.stringify({"checks":checks,"failures":failures,"max_step":max_step,"min_z":min_z,"human_min_z":inner}))
 scene.queue_free()
 for i in range(10):await process_frame
 quit(0 if failures==0 else 1)
