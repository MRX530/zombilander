extends SceneTree
const SITE = "building:-1:0:3"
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
 scene.continuous_vertical_enabled=true
 root.add_child(scene)
 var start:int=Time.get_ticks_msec()
 while scene.preparing and Time.get_ticks_msec()-start<120000:await process_frame
 if scene.preparing:quit(1);return
 scene.set_physics_process(false)
 scene.set_process(false)
 scene.select_quality(2)
 scene.global_sim.clock.seconds=200
 var data:Dictionary=scene.humans.supplies.active[SITE]
 scene.survival.interiors.doors[SITE]="open"
 scene.prepare_continuous_house(data.position)
 var portal=scene.continuous_portal
 var room=scene.continuous_room
 var ai=scene.continuous_vertical_ai
 var ground=portal.encounter
 var upper=scene.continuous_upper_encounter
 check(ai!=null,"vertical controller installed")
 if ai==null:quit(1);return
 for i in range(3):await physics_frame
 print("LANDINGS ",ground.routes.free_point(ai.LOWER)," ",upper.routes.free_point(ai.UPPER)," routes ",ground.routes.path(Vector2(0,3),ai.LOWER))
 check(ground.routes.free_point(ai.LOWER) and upper.routes.free_point(ai.UPPER),"both landings navigable")
 var cell:Vector2i=Grid.cell_at(portal.world_at(portal.exit))
 var population:Dictionary=scene.world.active[cell].zombies
 if population.is_empty():
  for source in scene.world.active:
   var roster:Dictionary=scene.world.active[source].zombies
   if roster.is_empty():continue
   var existing:String=roster.keys()[0];population[existing]=roster[existing];roster.erase(existing);break
 if population.is_empty():quit(1);return
 var zid:String=population.keys()[0]
 var z:Dictionary=population[zid];z.hp=60.0
 ground.attach_at(scene.world,room,cell,zid,Vector2(0,3.2))
 var m:Dictionary=ground.members[zid];m.last_player=true;m.memory=5.0
 var node:Node3D=m.node
 var before:Vector3=ai.position3(0,m)
 scene.player.position=room.to_global(Vector3(-1,0.05,2))
 scene.activate_continuous_house()
 scene.player.position=room.to_global(Vector3(-0.9,3.15,-1.4))
 scene.interior_floor=1;scene.interior=scene.continuous_upper;scene.interior_encounter=upper
 scene.continuous_stairs.set_view(true,1)
 scene.camera.position=scene.player.position+Vector3(13,15.5,13);scene.camera.look_at(scene.player.position+Vector3.UP*.5)
 var max_step:float=0.0
 var middle:bool=false
 var stair_hit:bool=false
 var stair_damage:float=0.0
 for i in range(1100):
  scene.step_continuous_portal(1.0/60.0)
  var f:int=1 if upper.members.has(zid) else 0
  if not (upper.members.has(zid) or ground.members.has(zid)):break
  var at:Vector3=ai.position3(f,m)
  max_step=maxf(max_step,before.distance_to(at));before=at
  if not middle and at.y>1.0 and at.y<2.1:
   middle=true
   check(scene.reserved_on_floors(false).has(zid),"stair actor remains reserved")
   var stair_origin:Vector3=at+Vector3(0,0.52,-0.8)
   var stair_strike:Dictionary=ai.strike(scene.world,stair_origin,Vector2.DOWN,5.0,1.5)
   stair_hit=stair_strike.get("id","")==zid and z.hp==55.0
   check(stair_hit,"player melee hits a zombie at physical stair elevation")
   var old_player:Vector3=scene.player.position
   scene.player.position=room.to_global(stair_origin)
   for j in range(70):stair_damage+=scene.step_continuous_portal(1.0/60.0)
   check(stair_damage>0.0 and stair_damage<=24.0,"stair zombie deals timed physical melee damage")
   scene.camera.position=scene.player.position+Vector3(13,15.5,13);scene.camera.look_at(scene.player.position+Vector3.UP*.5)
   scene.continuous_stairs.set_view(true,0)
   await shot("01-zombie-on-stair")
   scene.player.position=old_player
   scene.continuous_stairs.set_view(true,1)
   scene.camera.position=scene.player.position+Vector3(13,15.5,13);scene.camera.look_at(scene.player.position+Vector3.UP*.5)
   before=ai.position3(0,m)
  if f==1:break
 print("UP ",ai.trip," pos ",m.position," max ",max_step)
 check(middle,"zombie reaches intermediate elevation")
 check(upper.members.has(zid) and not ground.members.has(zid),"autonomous zombie ascends")
 check(m.node==node and population.has(zid) and z.hp==55.0,"same zombie node, identity and health")
 check(max_step<.06,"bounded 3D displacement")
 if not upper.members.has(zid):quit(1);return
 check(not ai.line(Vector3(m.position.x,0,m.position.y),ai.position3(1,m)),"height blocks attacks through slab")
 var origin:Vector3=ai.position3(1,m)+Vector3(-.4,0,0)
 var hit:Dictionary=ai.strike(scene.world,origin,Vector2.RIGHT,5.0,1.5)
 print("HIT ",hit)
 check(hit.get("id","")==zid and z.hp==50.0,"same-height melee damages actual zombie")
 var hp:float=z.hp
 check(ai.strike(scene.world,origin-Vector3.UP*3.1,Vector2.RIGHT,5.0,1.5).is_empty() and z.hp==hp,"no melee through floor")
 await shot("02-zombie-upper-floor")
 scene.player.position=room.to_global(Vector3(-.9,.05,2.0));scene.interior_floor=0;scene.interior=room;scene.interior_encounter=ground;scene.continuous_stairs.set_view(true,0)
 m.last_player=true;m.memory=5.0
 for i in range(1000):
  scene.step_continuous_portal(1.0/60.0)
  if ground.members.has(zid):break
 print("DOWN ",ai.trip," pos ",m.position)
 check(ground.members.has(zid) and not upper.members.has(zid),"zombie descends autonomously")
 check(m.node==node and z.hp==hp,"descent retains same node and hp")
 if not ground.members.has(zid):quit(1);return
 ground.retire(zid);portal.retry[zid]=portal.clock+1000.0
 var hid:String=""
 for id in scene.humans.active:
  if float(scene.humans.active[id].hp)>0 and str(scene.humans.active[id].get("sheltered_site",""))=="":hid=id;break
 if hid.is_empty():quit(1);return
 var h:Dictionary=scene.humans.active[hid];h.hp=100.0;h.fatigue=0.0
 ground.survivors.attach(scene.humans,room,hid,Vector2(0,3.2),false)
 var hm:Dictionary=ground.survivors.members[hid];var hn:Node3D=hm.node
 hm.resource="food"
 for c in room.containers:c.items.erase("food")
 var supply_before:int=int(h.food)
 var seen_up:bool=false
 var blocked_test:bool=false
 for i in range(1100):
  scene.step_continuous_portal(1.0/60.0)
  if not blocked_test and not ai.trip.is_empty() and ai.trip.get("id","")==hid and ai.trip.phase=="ramp" and ai.trip.height>1.0:
   blocked_test=true
   var current:Vector3=ai.position3(0,hm)
   var player_before:Vector3=scene.player.position
   var obstruct:Vector3=current+Vector3(0,0.45,-0.70)
   scene.player.position=room.to_global(obstruct)
   for j in range(90):scene.step_continuous_portal(1.0/60.0)
   var blocked_at:Vector3=ai.position3(0,hm)
   check(blocked_at.distance_to(obstruct)>=0.57 and ground.survivors.members.has(hid),"survivor waits on blocked stairs without overlap or teleport")
   scene.player.position=player_before
  if upper.survivors.members.has(hid):seen_up=true;break
 print("HUMAN UP ",ai.trip," mode ",hm.mode," pos ",hm.position)
 check(blocked_test,"stair obstruction exercised")
 check(seen_up,"survivor autonomously seeks upper-floor supplies")
 check(hm.node==hn and scene.reserved_on_floors(true).has(hid),"survivor identity and reservation retained")
 if not seen_up:quit(1);return
 scene.continuous_stairs.set_view(true,1)
 await shot("03-survivor-upper-floor")
 for i in range(2200):
  scene.step_continuous_portal(1.0/60.0)
  if ground.survivors.members.has(hid):break
 print("HUMAN DOWN ",ai.trip," mode ",hm.mode," pos ",hm.position," food ",h.food," initial ",supply_before)
 check(ground.survivors.members.has(hid) and not upper.survivors.members.has(hid),"survivor retreats by descending")
 check(hm.node==hn and scene.humans.active.has(hid),"same survivor node after descent")
 check(int(h.food)==supply_before+1,"one real upper-floor resource looted")
 check(ai.transfers>=4,"four completed continuous transfers")
 # A real close-quarters encounter at the upper landing, with both actors
 # temporarily controlled by the vertical combat adapter. Initial placement
 # is deliberate; movement and attack impacts are produced by the game.
 ground.survivors.release_one(scene.humans,hid)
 h.hp=100.0;h.courage=1.0;h.fatigue=0.0
 var defender:=Vector2(ai.UPPER.x,-2.60)
 check(upper.routes.free_point(defender),"upper landing defender has valid floor")
 upper.survivors.attach(scene.humans,scene.continuous_upper,hid,defender,true)
 z.hp=60.0
 ground.attach_at(scene.world,room,cell,zid,ai.LOWER)
 var zm:Dictionary=ground.members[zid];zm.last_player=true;zm.memory=5.0
 scene.player.position=room.to_global(Vector3(-0.9,3.15,-1.4));scene.interior_floor=1;scene.interior=scene.continuous_upper;scene.interior_encounter=upper
 scene.continuous_stairs.set_view(true,1)
 var exchanged:bool=false
 for i in range(1000):
  scene.step_continuous_portal(1.0/60.0)
  if float(z.hp)<60.0 and float(h.hp)<100.0:
   exchanged=true;break
 print("DUEL ",exchanged," zombie hp ",z.hp," human hp ",h.hp," trip ",ai.trip," counter ",ai.counter.get("id",""))
 check(exchanged,"survivor and infected exchange timed hits across open stair landing")
 check(not ai.counter.is_empty() and ai.counter.id==hid,"one shared combat controller owns the opponent clock")
 check(scene.reserved_on_floors(false).has(zid) and scene.reserved_on_floors(true).has(hid),"combat keeps both authoritative identities reserved")
 # Kill the travelling zombie with the authoritative damage system and ensure
 # the remaining NPC resumes its own floor simulation, with no stale owner.
 var damage:=preload("res://scripts/open_world/population/zombie_combat.gd")
 damage.hurt(scene.world.state,cell,zid,1000.0)
 scene.step_continuous_portal(1.0/60.0)
 check(ai.trip.is_empty() and ai.counter.is_empty(),"traveller death releases stair and combat ownership")
 check(upper.survivors.members.has(hid) and not upper.survivors.members[hid].get("vertical_engaged",false),"surviving defender resumes floor AI")
 print("C03_VERTICAL_AI ",JSON.stringify({"checks":checks,"failures":failures,"transfers":ai.transfers,"max_step":max_step}))
 scene.queue_free();for i in range(10):await process_frame
 quit(0 if failures==0 else 1)
