extends SceneTree
## Deterministic stress fixture: real existing identities, bounded admission,
## physical outdoor simulation, and time spent in the doorway adapter only.
const SITE = "building:-1:0:3"
const Grid = preload("res://scripts/open_world/core/chunk_coordinates.gd")
var checks: int = 0
var failures: int = 0
func _initialize(): call_deferred("run")
func check(ok:bool,label:String):
 checks+=1
 print("CHECK ","PASS " if ok else "FAIL ",label)
 if not ok:failures+=1;push_error("FAIL: "+label)
func run():
 var scene=load("res://scenes/open_world_exploration.tscn").instantiate()
 scene.world_seed=194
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
 var cell:Vector2i=Grid.cell_at(portal.world_at(portal.exit))
 var population:Dictionary=scene.world.active[cell].zombies
 # Use distinct existing zombie IDs from the loaded world, not clones.
 var selected:Array[String]=[]
 for source in scene.world.active:
  var roster:Dictionary=scene.world.active[source].zombies
  for id in roster.keys():
   if selected.size()>=30:break
   if source!=cell:
    population[id]=roster[id];roster.erase(id)
   selected.append(id)
  if selected.size()>=30:break
 # Sparse residential maps intentionally have few loaded infected. Pull
 # genuine generated populations from additional permitted sectors for the
 # synthetic stress scenario, then release those data-only sectors.
 for x in range(-12,13):
  if selected.size()>=30:break
  for y in range(-12,13):
   if selected.size()>=30:break
   var source=Vector2i(x,y)
   if scene.world.active.has(source) or not scene.world.permits(source):continue
   scene.world.load_cell(source)
   if not scene.world.active.has(source):continue
   var roster:Dictionary=scene.world.active[source].zombies
   for id in roster.keys():
    if selected.size()>=30:break
    population[id]=roster[id];roster.erase(id);selected.append(id)
   scene.world.unload_cell(source)
 check(selected.size()==30,"thirty distinct genuine infected in stress fixture")
 if selected.size()!=30:quit(1);return
 for i in range(selected.size()):
  var z:Dictionary=population[selected[i]]
  var at:Vector2=Vector2(0,5.35) if i==0 else Vector2(float((i%5)-2)*.65,6.3+float(i/5)*.6)
  z.position=portal.world_at(at)
  if Grid.cell_at(z.position)!=cell:z.position=portal.world_at(Vector2(0,6.2))
  z.target=portal.world_at(Vector2(0,1.0));z.memory=6.0
  z.hp=60.0
 var player_at:Vector2=Vector2(0,1.25)
 scene.player.position=room.to_global(Vector3(player_at.x,.12,player_at.y))
 scene.activate_continuous_house()
 portal.step(scene.world,scene.humans,SITE,player_at,.1)
 check(not portal.encounter.members.is_empty(),"doorway admission works under load")
 var times:Array[float]=[]
 var cap:int=0
 var rebuilds:int=portal.encounter.routes.rebuilds
 var ticks:int=600
 for i in range(ticks):
  # Outdoor pathfinding remains authoritative for the waiting horde.
  if i%3==0:
   var context:Dictionary=scene.zombies.simulation_context(Vector2.INF)
   context["focus"]=portal.world_at(player_at)
   context["interior_reserved"]=scene.reserved_on_floors(false)
   context["advanced_steer"]=scene.continuous_steer
   context["steer"]=scene.continuous_steer
   scene.zombies.routes.begin_tick()
   scene.world.step(.05,context)
  var stamp:int=Time.get_ticks_usec()
  scene.step_continuous_portal(1.0/60.0)
  times.append(float(Time.get_ticks_usec()-stamp)/1000.0)
  cap=maxi(cap,portal.encounter.members.size())
 check(cap>0 and cap<=portal.encounter.LIMIT,"interior admission and model count bounded")
 check(portal.encounter.routes.rebuilds==rebuilds,"no repeated navigation grid rebuild")
 var seen:Dictionary={}
 var duplicate:bool=false
 for c in scene.world.active:
  for id in scene.world.active[c].zombies:
   if seen.has(id):duplicate=true
   seen[id]=true
 check(not duplicate,"world contains no duplicate identities")
 var all_reserved:bool=true
 for id in portal.encounter.members:
  if not seen.has(id) or not scene.reserved_on_floors(false).has(id):all_reserved=false
 check(all_reserved,"every indoor infected has authoritative population record")
 times.sort()
 var total:float=0.0
 for ms in times:total+=ms
 var average:float=total/float(times.size())
 var p95:float=times[floori(float(times.size()-1)*.95)]
 print("C05_HORDE ",JSON.stringify({"checks":checks,"failures":failures,"fixture_zombies":selected.size(),"max_indoor":cap,"ticks":ticks,"adapter_avg_ms":average,"adapter_p95_ms":p95,"adapter_max_ms":times[-1],"grid_rebuilds":portal.encounter.routes.rebuilds-rebuilds}))
 scene.queue_free()
 for i in range(10):await process_frame
 quit(0 if failures==0 else 1)
