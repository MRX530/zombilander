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
	var body:=CharacterBody3D.new()
	var collider:=CollisionShape3D.new()
	var capsule:=CapsuleShape3D.new()
	capsule.radius=.30
	capsule.height=1.75
	collider.shape=capsule
	collider.position.y=.875
	body.add_child(collider)
	root.add_child(body)
	var start:=Vector2(path.get_center().x,path.end.y-.35)
	var finish:=Vector2(path.get_center().x,path.position.y+.35)
	var local:Vector2=p.origin.to_local(start)
	body.position=Vector3(local.x,p.surface_height_at(start)+.06,local.y)
	var target:Vector2=p.origin.to_local(finish)
	for i in range(180):
		await physics_frame
		var delta:=target-Vector2(body.position.x,body.position.z)
		if delta.length()<.12:break
		var direction:=delta.normalized()
		body.velocity=Vector3(direction.x*1.5,-2.0,direction.y*1.5)
		body.move_and_slide()
	check(Vector2(body.position.x,body.position.z).distance_to(target)<.20,"character capsule traverses chunk seam")
	var roads=preload("res://scripts/open_world/generation/road_network.gd").new(194)
	var fixtures:int=0
	for x in range(-3,4):
		for z in range(-1,2):
			var cell:=Vector2i(x,z)
			var d:Dictionary=world.generate(cell)
			if not d.town:continue
			for record in Yards.layout(cell,d,roads,194):
				fixtures+=1
				check(Yards.property_clear(record.rect,record.site,d),"pilot fixture inside property and clear of access")
	print("C7_2_FINAL ",JSON.stringify({"checks":checks,"failures":failures,"pilot_fixtures":fixtures,"remaining_distance":Vector2(body.position.x,body.position.z).distance_to(target)}))
	body.queue_free()
	p.queue_free()
	await process_frame
	quit(0 if failures==0 else 1)
