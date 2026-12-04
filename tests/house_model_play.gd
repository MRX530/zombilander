extends SceneTree
const Store=preload("res://scripts/open_world/persistence/save_store.gd")
const SITE="building:-1:0:3"
const SAVE="user://house_model_review_test.sav"
var checks:int=0
var failures:int=0
func _initialize(): call_deferred("run")
func check(ok:bool,label:String):
	checks+=1
	if not ok: failures+=1;push_error("FAIL: "+label)
func run():
	var scene=load("res://scenes/open_world_exploration.tscn").instantiate()
	scene.world_seed=194
	scene.continuous_green_enabled=false
	root.add_child(scene)
	var start:int=Time.get_ticks_msec()
	while scene.preparing and Time.get_ticks_msec()-start<90000:await process_frame
	if scene.preparing:push_error("FAIL warmup");quit(1);return
	scene.set_process(false);scene.set_physics_process(false)
	var info:Dictionary=scene.humans.supplies.active[SITE]
	var pos:Vector2=info.position
	var local:Vector2=scene.presenter.origin.to_local(pos)
	scene.player.position=Vector3(local.x,scene.presenter.field.height_at(pos.x,pos.y)+.15,local.y)
	check(scene.humans.supplies.entry_nearby(pos)==SITE,"original entrance resolves authored house")
	check(scene.survival.interiors.door(SITE)!="barred","normal entrance available")
	check(scene.enter_interior(pos),"real existing entry handler opens authored house")
	check(is_instance_valid(scene.interior) and scene.interior_site==SITE,"correct house interior")
	if is_instance_valid(scene.interior):scene.leave_interior()
	check(not is_instance_valid(scene.interior),"existing leave handler returns to exterior")
	scene.save_store=Store.new(SAVE)
	check(scene.save_game(pos),"real save writer accepts house model state")
	var saved:Dictionary=scene.save_store.load_valid(scene.living_save)
	check(not saved.is_empty(),"validated save is readable")
	check(scene.survival.interiors.explored.has(SITE),"original site exploration state retained")
	print("HOUSE_PLAY ",JSON.stringify({"checks":checks,"failures":failures,"site":SITE}))
	scene.queue_free()
	for i in range(6):await process_frame
	for suffix in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE+suffix))
	quit(0 if failures==0 else 1)
