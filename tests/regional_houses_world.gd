extends SceneTree
const Profile=preload("res://scripts/open_world/generation/finite_world.gd")
const Layout=preload("res://scripts/open_world/generation/settlement_layout.gd")
const Kit=preload("res://scripts/open_world/terrain/regional_houses.gd")
const World=preload("res://scripts/open_world/chunk_world.gd")
const Presenter=preload("res://scripts/open_world/terrain/chunk_presenter.gd")
var failures:int=0
var checks:int=0
var output:String=""
func _initialize():
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--output="):output=arg.trim_prefix("--output=")
 call_deferred("run")
func check(ok:bool,label:String):
 checks+=1
 if not ok:failures+=1;push_error("FAIL: "+label)
func run():
 var profile=Profile.new(194,64)
 profile.layout_id=Profile.TOWN_ID
 var layout=Layout.new(194,profile)
 var counts:Dictionary={}
 var zones:Dictionary={}
 var examples:Dictionary={}
 var used_ids:Dictionary={}
 var candidates:Dictionary={}
 var sample_scores:Dictionary={}
 var ids:Dictionary={}
 var houses:int=0
 var pilot:int=0
 var courts:int=0
 var galleries:int=0
 for y in range(profile.bounds.position.y,profile.bounds.end.y):
  for x in range(profile.bounds.position.x,profile.bounds.end.x):
   for lot in layout.describe(Vector2i(x,y)):
    if lot.kind!="house":continue
    houses+=1
    check(not ids.has(lot.id),"unique lot")
    ids[lot.id]=true
    if lot.get("scale_v3",false):pilot+=1;continue
    if lot.has("court_rect"):
     courts+=1
     check(layout.exterior_safe(lot.court_rect,layout.describe(lot.cell),lot.id,Vector2(lot.cell)*32.0,[]),"safe side court")
    if float(lot.get("gallery_depth",.36))>.8:galleries+=1
    var design:Dictionary=Kit.describe(lot)
    check(design==Kit.describe(lot),"stable site design")
    var name:String=Kit.FORMS[design.form]
    counts[name]=int(counts.get(name,0))+1
    var zone:String=lot.get("zone_id","pueblo")
    zones[zone]=int(zones.get(zone,0))+1
    # Prefer lived-in, interior-map lots facing the canonical game camera.
    var score:float=-float(maxi(absi(x),absi(y)))+float(lot.has("court_rect"))*4.0+float(lot.facing.x+lot.facing.y)*3.0
    if lot.get("zone_id","") in ["barrio","pueblo","periferia","colmados"]:score+=7.0
    var key:String
    if lot.get("regional_upper",false):
     key="urban-"+str(lot.urban_design)
    elif design.form in [1,2,3,5]:
     key="zinc-"+str(design.design)+"-form-"+str(design.form)
    else:
     key=name+"-"+str(design.design)
    if not candidates.has(key) or score>float(sample_scores.get(key,-INF)):
     candidates[key]=lot
     sample_scores[key]=score
 # The four zinc construction subtypes share their roof across form labels.
 # Select one per actual subtype, plus four clay and four concrete designs.
 for key in candidates:
  var lot:Dictionary=candidates[key]
  var design:Dictionary=Kit.describe(lot)
  var actual:String=key
  if key.begins_with("zinc-"):
   actual="zinc-subtype-"+str(design.design)
  if not examples.has(actual) or float(sample_scores[key])>float(sample_scores.get("selected-"+actual,-INF)):
   examples[actual]=lot
   sample_scores["selected-"+actual]=sample_scores[key]
 for key in examples:
  var id:String=examples[key].id
  check(not used_ids.has(id),"unique review parcel "+key)
  used_ids[id]=true
 check(examples.size()==15,"15 distinct review recipes")
 check(counts.size()==6,"all six architectural families generated")
 check(houses>1000,"world-wide housing stock")
 check(courts>100,"regional courtyard coverage")
 check(galleries>100,"regional gallery clearance")
 var world=World.new(194,2,64,Profile.TOWN_ID)
 var presenter=Presenter.new()
 root.add_child(presenter)
 presenter.setup(world)
 var chunk:=Node3D.new()
 root.add_child(chunk)
 for name in examples:
  var lot:Dictionary=examples[name]
  presenter.add_building(chunk,lot)
  var home:Node3D=chunk.get_child(chunk.get_child_count()-1)
  check(home.get_meta("regional_house_profile")==Kit.describe(lot),"actual runtime family "+name)
  if name.begins_with("zinc-subtype-"):
   check(home.has_meta("regional_zinc_subtype"),"authored subtype "+name)
   check(home.has_node("RegionalHouseShell/RegionalRoof"),"closed roof exists "+name)
  if name.begins_with("urban-"):
   check(home.has_node("RegionalHouseShell/RegionalUpperShell"),"real two storey shell "+name)
  check(int(home.get_meta("regional_house_batches"))<=10,"bounded facade batches "+name)
  check(home.find_children("*","CollisionShape3D",true,false).size()==1,"legacy collision retained "+name)
  check(home.get_meta("building_id")==lot.id,"site identity "+name)
 chunk.queue_free()
 presenter.queue_free()
 for i in range(5):await process_frame
 if not output.is_empty() and DisplayServer.get_name()!="headless":
  DirAccess.make_dir_recursive_absolute(output)
  root.size=Vector2i(960,540)
  var scene=load("res://scenes/open_world_exploration.tscn").instantiate()
  root.add_child(scene)
  var start:int=Time.get_ticks_msec()
  while scene.preparing and Time.get_ticks_msec()-start<120000:await process_frame
  if scene.preparing:quit(1);return
  scene.set_process(false);scene.set_physics_process(false)
  scene.select_quality(2)
  scene.presenter.prediction.enabled=false
  for name in examples:
   var lot:Dictionary=examples[name]
   var p:Vector2=lot.position+Vector2(lot.footprint.x*.5+1.2,lot.footprint.y*.5+1.2)
   for i in range(30):
    scene.presenter.sync_at(p,25)
    if scene.presenter.presented.size()==scene.world.expected_chunks(p):break
    await process_frame
   check(scene.presenter.presented.size()==scene.world.expected_chunks(p),"complete streamed neighborhood "+name)
   var local:Vector2=scene.presenter.origin.to_local(p)
   scene.player.position=Vector3(local.x,scene.presenter.field.height_at(p.x,p.y)+.15,local.y)
   scene.camera_visibility.clear()
   scene.global_sim.clock.seconds=200
   scene.hud_clock=1.0
   scene.update_view(false)
   scene.camera.position=scene.player.position+Vector3(13,15.5,13)
   scene.camera.look_at(scene.player.position+Vector3.UP*.5)
   scene.camera.size=18.5
   var focus:Node3D
   for child in scene.presenter.presented[lot.cell].get_children():
    if child.get_meta("building_id","")==lot.id:focus=child;break
   for i in range(3):await process_frame
   check(is_instance_valid(focus) and focus.is_visible_in_tree(),"visible target "+name)
   print("REGIONAL_REVIEW ",JSON.stringify({"recipe":name,"id":lot.id,"profile":Kit.describe(lot),"upper":lot.get("regional_upper",false),"gallery":lot.get("gallery_depth",.36),"court":lot.has("court_rect")}))
   await RenderingServer.frame_post_draw
   check(root.get_texture().get_image().save_png(output.path_join(name+".png"))==OK,"real viewport "+name)
  scene.queue_free()
  for i in range(5):await process_frame
 print("REGIONAL_HOUSES ",JSON.stringify({"checks":checks,"failures":failures,"houses":houses,"pilot":pilot,"courts":courts,"galleries":galleries,"families":counts,"zones":zones}))
 quit(0 if failures==0 else 1)
