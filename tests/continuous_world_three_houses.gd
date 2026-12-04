extends SceneTree
## Default world, not a separate art scene. Preserve exact parcel IDs through streaming.
const Candidate=preload("res://scripts/open_world/terrain/house_two_storey_preview.gd")
const GREEN="building:-1:0:3"
const TILE="building:-1:0:0"
const SITES=[GREEN,TILE,Candidate.SITE]
const MODELS=["CasaModelo","CasaTejas","CasaDosPlantas"]
var checks:int=0
var failures:int=0
func _initialize():call_deferred("run")
func check(ok:bool,label:String):
 checks+=1
 print("CHECK ","PASS " if ok else "FAIL ",label)
 if not ok:failures+=1;push_error("FAIL: "+label)
func find_home(scene,site:String)->Node3D:
 for chunk in scene.presenter.presented.values():
  for node in chunk.get_children():
   if node.get_meta("building_id","")==site:return node
 return null
func stream(scene,point:Vector2):
 for i in range(8):
  scene.presenter.sync_at(point,25)
  await process_frame
 scene.humans.sync(scene.world,scene.presenter.presented)
func run():
 var scene=load("res://scenes/open_world_exploration.tscn").instantiate()
 root.add_child(scene)
 var start:int=Time.get_ticks_msec()
 while scene.preparing and Time.get_ticks_msec()-start<120000:await process_frame
 if scene.preparing:quit(1);return
 scene.set_physics_process(false);scene.set_process(false)
 check(scene.world_seed==194 and Candidate.enabled,"normal default game starts with third house enabled")
 check(not scene.continuous_vertical_enabled,"green prototype stairs remain off")
 var locations:Dictionary={}
 for i in range(SITES.size()):
  var site:String=SITES[i]
  var home:Node3D=find_home(scene,site)
  check(is_instance_valid(home) and home.has_node(MODELS[i]),"original parcel contains "+MODELS[i])
  check(scene.humans.supplies.active.has(site),"shared finite supply site "+site)
  if not scene.humans.supplies.active.has(site):quit(1);return
  locations[site]=scene.humans.supplies.active[site].position
  scene.survival.interiors.doors[site]="open"
  scene.prepare_continuous_house(locations[site],site)
  check(scene.continuous_site==site and is_instance_valid(scene.continuous_room),"continuous entry selected "+site)
  check(is_instance_valid(scene.continuous_stairs)==(site==Candidate.SITE),"vertical layout only for third site "+site)
 var data:Dictionary=scene.humans.supplies.active[Candidate.SITE]
 check(data.architecture.upper and data.architecture.flat and is_equal_approx(float(data.architecture.rise),3.10),"world supply metadata matches upper architecture")
 var stocks:Dictionary={}
 for site in SITES:stocks[site]=scene.humans.supplies.stores[site].duplicate(true)
 scene.evict_distant_continuous(locations[Candidate.SITE]+Vector2(160,0))
 await stream(scene,locations[Candidate.SITE]+Vector2(160,0))
 for site in SITES:check(not is_instance_valid(find_home(scene,site)),"property unloads "+site)
 await stream(scene,locations[GREEN])
 for i in range(SITES.size()):
  var site:String=SITES[i]
  var home:Node3D=find_home(scene,site)
  check(is_instance_valid(home) and home.has_node(MODELS[i]),"property restored after streaming "+site)
  check(scene.humans.supplies.stores[site]==stocks[site],"same finite stock after streaming "+site)
 var count:int=0
 for chunk in scene.presenter.presented.values():
  for node in chunk.get_children():
   if node.has_node("CasaDosPlantas"):count+=1
 check(count==1,"no duplicated authored upper house")
 scene.prepare_continuous_house(locations[Candidate.SITE],Candidate.SITE)
 check(scene.continuous_site==Candidate.SITE and is_instance_valid(scene.continuous_stairs),"two-storey interior restored after return")
 print("C06_WORLD ",JSON.stringify({"checks":checks,"failures":failures,"properties":SITES.size()}))
 scene.queue_free()
 for i in range(8):await process_frame
 quit(0 if failures==0 else 1)
