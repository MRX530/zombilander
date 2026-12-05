extends SceneTree
const World=preload("res://scripts/open_world/chunk_world.gd")
const Presenter=preload("res://scripts/open_world/terrain/chunk_presenter.gd")
const Zombies=preload("res://scripts/open_world/population/zombie_presenter.gd")
const Yards=preload("res://scripts/open_world/terrain/residential_yards.gd")
var checks:int=0
var failures:int=0
func _initialize():call_deferred("run")
func check(ok:bool,label:String):
 checks+=1
 if not ok:failures+=1;push_error("FAIL: "+label)
func run():
 var world=World.new(194,2,64,World.Profile.TOWN_ID)
 var presenter=Presenter.new()
 root.add_child(presenter)
 presenter.setup(world)
 presenter.prediction.enabled=false
 var at:=Vector2.ZERO
 var found:bool=false
 for x in range(-12,13):
  if found:break
  for y in range(-12,13):
   if found:break
   var cell:=Vector2i(x,y)
   var data:Dictionary=world.generate(cell)
   if data.town:continue
   for lot in data.buildings:
    if lot.has("court_rect"):
     at=lot.position;found=true;break
 check(found,"regional court exists")
 if not found:quit(1);return
 for i in range(10):presenter.sync_at(at,25)
 var zombies=Zombies.new()
 root.add_child(zombies)
 zombies.setup(world,presenter)
 zombies.update_obstacles()
 var count:int=0
 for cell in presenter.presented:
  var chunk:Node3D=presenter.presented[cell]
  var records:Array=chunk.get_meta("residential_yards",[])
  var prior:Array=[]
  for record in records:
   if not record.kind.begins_with("regional_"):continue
   check(Yards.regional_safe(record.rect,cell,world.active[cell].buildings,presenter.roads,prior,chunk.get_meta("trees",[]),chunk.get_meta("roadside_props",[])),"regional obstacle respects building/road/entrance")
   prior.append(record)
   check(chunk.get_meta("town_solids",[]).has(record.rect),"registered physical footprint")
   check(zombies.routes.blocked_point(record.rect.get_center()),"outdoor NPC routing blocks fixture")
   check(chunk.has_node("DomesticYards"),"visible fixture batch")
   count+=1
 check(count>0,"actual regional fixtures created")
 print("REGIONAL_BOUNDARIES ",JSON.stringify({"checks":checks,"failures":failures,"fixtures":count}))
 zombies.queue_free();presenter.queue_free()
 await process_frame
 quit(0 if failures==0 else 1)
