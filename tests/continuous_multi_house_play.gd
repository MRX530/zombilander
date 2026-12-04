extends SceneTree
## Both authored properties remain independent while a real NPC occupies one.
const GREEN = "building:-1:0:3"
const TILE = "building:-1:0:0"
const Grid = preload("res://scripts/open_world/core/chunk_coordinates.gd")
var failures:int=0
var checks:int=0
func _initialize(): call_deferred("run")
func check(ok:bool,label:String):
 checks+=1
 print("CHECK ","PASS " if ok else "FAIL ",label)
 if not ok: failures+=1;push_error("FAIL: "+label)
func run():
 var scene=load("res://scenes/open_world_exploration.tscn").instantiate()
 scene.world_seed=194
 root.add_child(scene)
 var start:int=Time.get_ticks_msec()
 while scene.preparing and Time.get_ticks_msec()-start<90000: await process_frame
 if scene.preparing:quit(1);return
 scene.set_physics_process(false)
 scene.set_process(false)
 var a:Dictionary=scene.humans.supplies.active[GREEN]
 var b:Dictionary=scene.humans.supplies.active[TILE]
 scene.survival.interiors.doors[GREEN]="open"
 scene.survival.interiors.doors[TILE]="closed"
 scene.prepare_continuous_house(a.position,GREEN)
 var portal=scene.continuous_portal
 var room=scene.continuous_room
 var cell:Vector2i=Grid.cell_at(portal.world_at(portal.exit))
 var population:Dictionary=scene.world.active[cell].zombies
 if population.is_empty():
  for source in scene.world.active:
   var roster:Dictionary=scene.world.active[source].zombies
   if roster.is_empty():continue
   var existing:String=roster.keys()[0];population[existing]=roster[existing];roster.erase(existing);break
 if population.is_empty():quit(1);return
 var id:String=population.keys()[0]
 var z:Dictionary=population[id]
 z.position=portal.world_at(Vector2(0,5.35));z.memory=5.0
 scene.player.position=room.to_global(Vector3(0,.12,1.25))
 portal.step(scene.world,scene.humans,GREEN,Vector2(0,1.25),.1)
 check(portal.encounter.members.has(id),"existing actor admitted")
 if not portal.encounter.members.has(id):quit(1);return
 for i in range(130): portal.step(scene.world,scene.humans,GREEN,Vector2(0,1.25),1.0/60.0)
 check(portal.encounter.members.has(id) and portal.encounter.members[id].position.y<3.7,"actor has physically entered before switching")
 if not portal.encounter.members.has(id):quit(1);return
 var instance:int=portal.encounter.members[id].node.get_instance_id()
 var hp:float=z.hp
 var original:Vector2=portal.encounter.members[id].position
 scene.prepare_continuous_house(b.position,TILE)
 check(scene.continuous_site==TILE,"other home can prepare while green occupied")
 check(scene.continuous_parked.has(GREEN),"occupied home retained")
 check(scene.reserved_on_floors(false).has(id),"global actor reservation retained")
 if scene.continuous_site!=TILE:quit(1);return
 check(scene.continuous_room!=room and scene.continuous_room.entrance_state=="closed","independent room and door")
 var tile_room=scene.continuous_room
 scene.player.position=tile_room.to_global(Vector3(0,0,5.5))
 # The remote encounter continues to advance instead of being destroyed.
 scene.step_continuous_portal(.02)
 check(portal.encounter.members.has(id),"remote actor not released on switching")
 if not portal.encounter.members.has(id):quit(1);return
 check(portal.encounter.members[id].node.get_instance_id()==instance,"same physical actor node")
 check(z.hp==hp,"same authoritative health")
 check(portal.encounter.members[id].position.distance_to(original)<.1,"no remote teleport")
 check(not scene.continuous_portal.encounter.members.has(id),"no duplicate admission")
 scene.operate_door(GREEN,"door_toggle",false)
 check(room.entrance_state==scene.survival.interiors.door(GREEN),"parked door state synchronized")
 scene.prepare_continuous_house(a.position,GREEN)
 check(scene.continuous_room==room and scene.continuous_portal==portal,"same occupied room resumed")
 check(not scene.continuous_parked.has(GREEN),"one current owner of home")
 check(portal.encounter.members.has(id) and portal.encounter.members[id].node.get_instance_id()==instance,"identity retained on return")
 print("C04_MULTI ",JSON.stringify({"checks":checks,"failures":failures}))
 scene.queue_free()
 for i in range(10):await process_frame
 quit(0 if failures==0 else 1)
