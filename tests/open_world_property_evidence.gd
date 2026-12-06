extends SceneTree
const World=preload("res://scripts/open_world/chunk_world.gd")
const Presenter=preload("res://scripts/open_world/terrain/chunk_presenter.gd")
var failures:int=0
var checks:int=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1;push_error("FAIL: "+label)
func run()->void:
	var world:=World.new(194,1,64,World.Profile.TOWN_ID)
	world.load_cell(Vector2i(-2,-1))
	var legacy:Dictionary=world.snapshot()
	legacy.erase("population_revision")
	legacy.erase("discovered")
	var restored:=World.new()
	check(restored.restore(legacy),"older optional fields absent")
	check(restored.snapshot().populations==legacy.populations,"population records retained")
	check(restored.generate(Vector2i(-2,-1)).parcel_plan==world.generate(Vector2i(-2,-1)).parcel_plan,"property regenerated")
	var p:=Presenter.new()
	root.add_child(p)
	p.setup(restored)
	var sun:=DirectionalLight3D.new()
	root.add_child(sun)
	sun.rotation_degrees=Vector3(-55,-35,0)
	sun.light_energy=1.2
	var env:=WorldEnvironment.new()
	env.environment=Environment.new()
	env.environment.background_mode=Environment.BG_COLOR
	env.environment.background_color=Color("#8497a6")
	env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color=Color.WHITE
	env.environment.ambient_light_energy=.65
	root.add_child(env)
	var camera:=Camera3D.new()
	root.add_child(camera)
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=24
	camera.current=true
	for item in [{"at":Vector2(-16,16),"name":"pilot"},{"at":Vector2(-49,-1),"name":"access"}]:
		var at:Vector2=item.at
		p.sync_at(at,25)
		var local:Vector2=p.origin.to_local(at)
		var focus:=Vector3(local.x,p.surface_height_at(at),local.y)
		camera.position=focus+Vector3(13,18,13)
		camera.look_at(focus)
		for i in range(12):await process_frame
		await RenderingServer.frame_post_draw
		var img:=root.get_texture().get_image()
		check(img!=null and not img.is_empty(),"rendered viewport")
		if img!=null and not img.is_empty():
			check(img.save_png("res://build/c7-2h/"+item.name+".png")==OK,"capture written")
	print("C7_2_EVIDENCE ",JSON.stringify({"checks":checks,"failures":failures}))
	quit(0 if failures==0 else 1)
