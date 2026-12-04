extends SceneTree
const Store=preload("res://scripts/open_world/persistence/save_store.gd")
const Tile=preload("res://scripts/open_world/terrain/house_tile_variant.gd")
const SITE="building:-1:0:0"
const SAVE="user://house_tile_review_test.sav"
var checks:int=0
var failures:int=0
func _initialize(): call_deferred("run")
func check(ok:bool,label:String):
	checks+=1
	if not ok: failures+=1;push_error("FAIL: "+label)
func run():
	Tile.enabled=true
	var scene=load("res://scenes/open_world_exploration.tscn").instantiate()
	scene.world_seed=194
	# Legacy compatibility probe; continuous navigation has its own physical tests.
	scene.continuous_green_enabled=false
	root.add_child(scene)
	var start:int=Time.get_ticks_msec()
	while scene.preparing and Time.get_ticks_msec()-start<90000:await process_frame
	if scene.preparing:push_error("FAIL warmup");quit(1);return
	scene.set_process(false);scene.set_physics_process(false)
	var home:Node3D
	for candidate in scene.presenter.presented[Vector2i(-1,0)].get_children():
		if candidate.get_meta("building_id","")==SITE:home=candidate;break
	var model:Node3D=home.get_node("CasaTejas")
	for spec in [[Vector3(0,0,4.36),true],[Vector3(1.65,0,4.36),false]]:
		var at:Vector3=home.to_global(spec[0])
		var world_at:Vector2=scene.presenter.origin.to_world(Vector2(at.x,at.z))
		scene.player.position=Vector3(at.x,scene.presenter.field.height_at(world_at.x,world_at.y)+.15,at.z)
		await create_timer(.22).timeout
		check(model.porch.material_override==(model.porch_clear if spec[1] else model.porch_opaque),"canopy transparency observes real actor position")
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
	print("TILE_PLAY ",JSON.stringify({"checks":checks,"failures":failures,"site":SITE}))
	scene.queue_free()
	for i in range(6):await process_frame
	for suffix in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE+suffix))
	quit(0 if failures==0 else 1)
