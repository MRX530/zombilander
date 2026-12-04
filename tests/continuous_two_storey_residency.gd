extends SceneTree
const Candidate=preload("res://scripts/open_world/terrain/house_two_storey_preview.gd")
const SITE = "building:-2:0:0"
const Grid = preload("res://scripts/open_world/core/chunk_coordinates.gd")
const Residency = preload("res://scripts/open_world/survival/continuous_residency.gd")
const Snapshot = preload("res://scripts/open_world/persistence/session_snapshot.gd")
const Exploration = preload("res://scripts/open_world/exploration.gd")
var checks: int = 0
var failures: int = 0
var output: String = ""
func _initialize():
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--output="):output=arg.trim_prefix("--output=")
 call_deferred("run")
func check(ok: bool,label: String):
 checks+=1
 print("CHECK ","PASS " if ok else "FAIL ",label)
 if not ok: failures+=1;push_error("FAIL: "+label)
func run():
 root.size=Vector2i(960,540)
 if not output.is_empty():DirAccess.make_dir_recursive_absolute(output)
 var scene=load("res://scenes/open_world_exploration.tscn").instantiate()
 scene.world_seed=194
 Candidate.enabled=true
 scene.continuous_vertical_enabled=false
 root.add_child(scene)
 var start:int=Time.get_ticks_msec()
 while scene.preparing and Time.get_ticks_msec()-start<120000:await process_frame
 if scene.preparing:quit(1);return
 scene.set_physics_process(false);scene.set_process(false)
 var data:Dictionary=scene.humans.supplies.active[SITE]
 scene.survival.interiors.doors[SITE]="open"
 scene.prepare_continuous_house(data.position,SITE)
 var portal=scene.continuous_portal
 var room=scene.continuous_room
 var ai=scene.continuous_vertical_ai
 var cell:Vector2i=Grid.cell_at(portal.world_at(portal.exit))
 var population:Dictionary=scene.world.active[cell].zombies
 if population.is_empty():
  for source in scene.world.active:
   var roster:Dictionary=scene.world.active[source].zombies
   if roster.is_empty():continue
   var existing:String=roster.keys()[0];population[existing]=roster[existing];roster.erase(existing);break
 if population.is_empty():quit(1);return
 var id:String=population.keys()[0]
 var z:Dictionary=population[id];z.position=portal.world_at(portal.exit);z.target=z.position;z.hp=42.0
 var upper=scene.continuous_upper_encounter
 check(upper.attach_at(scene.world,scene.continuous_upper,cell,id,Vector2(-0.9,-1.4))==id,"upper resident uses original zombie")
 var hid:String=""
 for candidate in scene.humans.active:
  if str(scene.humans.active[candidate].get("sheltered_site",""))=="":hid=candidate;break
 if hid.is_empty():quit(1);return
 var h:Dictionary=scene.humans.active[hid]
 h.position=portal.world_at(portal.exit);h.hp=71.0
 check(portal.encounter.survivors.attach(scene.humans,room,hid,Vector2(-0.7,2.9),false)==hid,"ground survivor attached")
 portal.encounter.survivors.members[hid].looted=true
 var a:Vector2=upper.members[id].position
 var b:Vector2=portal.encounter.survivors.members[hid].position
 var live_records:Dictionary=Residency.collect(SITE,scene.continuous_context(),scene.humans)
 check(live_records.size()==2,"two compact live records")
 var payload:Dictionary=Snapshot.capture(scene.world,scene.humans,scene.global_sim,scene.survival,data.position)
 Residency.write_snapshot(payload,live_records)
 var staged:Dictionary=Snapshot.stage(payload,scene.world.radius)
 check(not staged.is_empty(),"live occupied home save accepted")
 if not staged.is_empty():check(staged.continuous_residency.size()==2,"save retains both records")
 var corrupted:Dictionary=payload.duplicate(true);corrupted.world.populations[cell][id][Residency.KEY].floor=9
 check(Snapshot.stage(corrupted,scene.world.radius).is_empty(),"invalid floor in save rejected")
 var room_id:int=room.get_instance_id()
 scene.evict_distant_continuous(data.position+Vector2(32,0))
 await process_frame
 check(not is_instance_id_valid(room_id),"distant occupied interior actually freed")
 check(scene.continuous_portal==null and scene.residency.sleeping.size()==2,"only compact data retained")
 check(scene.reserved_on_floors(false).has(id) and scene.reserved_on_floors(true).has(hid),"sleeping actors reserved from exterior")
 check(z[Residency.KEY].position==a and h[Residency.KEY].position==b,"exact positions retained")
 # Real world cell unload/load, with the data-only remote simulator between.
 scene.world.unload_cell(cell)
 scene.humans.dormant[cell]={hid:h};scene.humans.active.erase(hid)
 var old_z:Vector2=scene.world.changed[cell][id].position
 var old_h:Vector2=h.position
 scene.global_sim.remote.evolve(scene.world,scene.humans,cell,scene.global_sim.clock.seconds+15,12.0,scene.global_sim.journal)
 check(scene.world.changed[cell].has(id) and scene.world.changed[cell][id].hp==42.0 and scene.world.changed[cell][id].position==old_z,"remote zombie stays in hibernation")
 check(scene.humans.dormant[cell].has(hid) and h.hp==71.0 and h.position==old_h,"remote survivor stays in hibernation")
 scene.world.load_cell(cell)
 scene.humans.active[hid]=scene.humans.dormant[cell][hid];scene.humans.dormant.erase(cell)
 scene.prepare_continuous_house(data.position,SITE)
 check(scene.residency.sleeping.is_empty(),"both records rehydrated")
 if scene.continuous_portal==null:quit(1);return
 var restored_upper=scene.continuous_upper_encounter
 var restored_ground=scene.continuous_portal.encounter
 check(restored_upper.members.has(id) and not restored_ground.members.has(id),"same zombie same floor")
 check(restored_ground.survivors.members.has(hid),"same survivor same floor")
 if not restored_upper.members.has(id) or not restored_ground.survivors.members.has(hid):quit(1);return
 check(restored_upper.members[id].position==a and restored_ground.survivors.members[hid].position==b,"exact indoor coordinates after real chunk unload")
 check(scene.world.active[cell].zombies[id].hp==42.0 and scene.humans.active[hid].hp==71.0,"authoritative health unchanged")
 check(restored_ground.survivors.members[hid].looted,"looted state retained")
 check(not scene.world.active[cell].zombies[id].has(Residency.KEY) and not scene.humans.active[hid].has(Residency.KEY),"sleep markers removed only after reattachment")
 check(scene.continuous_vertical_ai.begin(1,id,false),"descent begins after restore")
 var mid:bool=false
 var at:Vector3=Vector3.ZERO
 var local_player=Vector3(-2,0,2)
 for i in range(900):
  scene.continuous_vertical_ai.step(scene.world,scene.humans,local_player,0,1.0/60.0)
  var trip:Dictionary=scene.continuous_vertical_ai.trip
  if trip.get("phase","")=="ramp" and float(trip.height)>1.0 and float(trip.height)<2.1:
   mid=true;at=scene.continuous_vertical_ai.position3(1,restored_upper.members[id]);break
 check(mid,"actor physically halfway down stairs")
 if mid:
  scene.evict_distant_continuous(data.position+Vector2(32,0))
  await process_frame
  check(scene.residency.sleeping[id].ramp,"stair progress serialized")
  scene.prepare_continuous_house(data.position,SITE)
  var ai2=scene.continuous_vertical_ai
  check(ai2.trip.get("phase","")=="ramp" and ai2.trip.id==id,"stair reservation restored")
  if ai2.trip.get("id","")==id:
   check(ai2.position3(1,scene.continuous_upper_encounter.members[id]).distance_to(at)<.001,"exact intermediate 3D position")
   for i in range(900):
    ai2.step(scene.world,scene.humans,local_player,0,1.0/60.0)
    if scene.continuous_portal.encounter.members.has(id):break
   check(scene.continuous_portal.encounter.members.has(id),"resumed stair traversal completes")
 # Rebuild the scene from the saved snapshot, not from retained nodes.
 scene.queue_free()
 for i in range(10):await process_frame
 if not staged.is_empty():
  Exploration.pending_session=staged
  var fresh=load("res://scenes/open_world_exploration.tscn").instantiate()
  root.add_child(fresh)
  # Graphical warmup yields frames. Stop gameplay immediately after adding
  # the scene so an already restored actor cannot move before measurement.
  fresh.set_physics_process(false);fresh.set_process(false)
  var begin:int=Time.get_ticks_msec()
  while fresh.preparing and Time.get_ticks_msec()-begin<120000:await process_frame
  check(not fresh.preparing,"saved game reconstructs new scene")
  fresh.set_physics_process(false);fresh.set_process(false)
  fresh.prepare_continuous_house(data.position,SITE)
  fresh.humans.sync(fresh.world,fresh.presenter.presented)
  fresh.humans.process_pending(fresh.world,fresh.presenter.presented,25)
  fresh.residency.resume(SITE,fresh.continuous_context(),fresh.world,fresh.humans)
  check(fresh.continuous_upper_encounter!=null and fresh.continuous_upper_encounter.members.has(id),"saved second-floor NPC recreated without opt-in flag")
  check(fresh.continuous_portal!=null and fresh.continuous_portal.encounter.survivors.members.has(hid),"saved ground-floor survivor recreated")
  if fresh.continuous_upper_encounter!=null and fresh.continuous_upper_encounter.members.has(id) and fresh.continuous_portal.encounter.survivors.members.has(hid):
   print("RESTORE_POSITIONS ",fresh.continuous_upper_encounter.members[id].position," / ",a,"; ",fresh.continuous_portal.encounter.survivors.members[hid].position," / ",b)
   check(fresh.continuous_upper_encounter.members[id].position==a and fresh.continuous_portal.encounter.survivors.members[hid].position==b,"saved coordinates exact in fresh scene")
   check(fresh.world.active[cell].zombies[id].hp==42.0 and fresh.humans.active[hid].hp==71.0,"saved health exact in fresh scene")
   if not output.is_empty() and DisplayServer.get_name()!="headless":
    fresh.select_quality(2)
    fresh.player.position=fresh.continuous_room.to_global(Vector3(0,.12,1.25))
    fresh.activate_continuous_house()
    fresh.camera.position=fresh.player.position+Vector3(13,15.5,13)
    fresh.camera.look_at(fresh.player.position+Vector3.UP*.5)
    for i in range(5):await process_frame
    await RenderingServer.frame_post_draw
    check(root.get_texture().get_image().save_png(output.path_join("01-restored-house.png"))==OK,"capture restored home")
  fresh.queue_free()
  for i in range(10):await process_frame
 print("C06_RESIDENCY ",JSON.stringify({"checks":checks,"failures":failures}))
 quit(0 if failures==0 else 1)
