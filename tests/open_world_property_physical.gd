extends SceneTree
const World=preload("res://scripts/open_world/chunk_world.gd")
const Presenter=preload("res://scripts/open_world/terrain/chunk_presenter.gd")
const Zombies=preload("res://scripts/open_world/population/zombie_presenter.gd")
const Yards=preload("res://scripts/open_world/terrain/residential_yards.gd")
var checks:int=0
var failures:int=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1;push_error("FAIL: "+label)
func run()->void:
	var world:=World.new(194,1,64,World.Profile.TOWN_ID)
	var owner:=Vector2i(-2,-1)
	var data:Dictionary=world.generate(owner)
	var rec:Dictionary=data.parcel_plan["building:-2:-1:0"]
	var path:Rect2=rec.access[0]
	var p:=Presenter.new()
	root.add_child(p)
	p.setup(world)
	p.sync_at(path.get_center(),25)
	await physics_frame
	await physics_frame
	var area:float=0.0
	for member in [owner,Vector2i(-2,0)]:
		var chunk:Node3D=p.presented.get(member)
		check(chunk!=null,"chunk presented "+str(member))
		if chunk==null:continue
		for piece in chunk.get_meta("property_access_pieces",[]):
			if piece.id==rec.id:area+=piece.rect.get_area()
	check(absf(area-path.get_area())<0.01,"continuous clipped access mesh")
	var space:PhysicsDirectSpaceState3D=p.get_world_3d().direct_space_state
	for i in range(9):
		var at:=Vector2(path.get_center().x,lerpf(path.position.y+0.15,path.end.y-0.15,float(i)/8.0))
		var local:Vector2=p.origin.to_local(at)
		var y:float=p.surface_height_at(at)
		var ray:=PhysicsRayQueryParameters3D.create(Vector3(local.x,y+1.5,local.y),Vector3(local.x,y-1.5,local.y))
		var hit:Dictionary=space.intersect_ray(ray)
		check(not hit.is_empty() and absf(float(hit.position.y)-y)<0.18,"physical walking surface")
	var restored:=World.new()
	check(restored.restore(world.snapshot()),"save format accepted")
	check(restored.generate(owner).parcel_plan==data.parcel_plan,"stable property after restore")
	print("C7_2_PHYSICAL ",JSON.stringify({"checks":checks,"failures":failures,"area":area,"expected_area":path.get_area()}))
	p.queue_free()
	await process_frame
	quit(0 if failures==0 else 1)
