extends SceneTree
const World=preload("res://scripts/open_world/chunk_world.gd")
const Presenter=preload("res://scripts/open_world/terrain/chunk_presenter.gd")
const Zombies=preload("res://scripts/open_world/population/zombie_presenter.gd")
const Supplies=preload("res://scripts/open_world/survivors/supply_sites.gd")
const Routes=preload("res://scripts/open_world/navigation/local_routes.gd")
var failures:int=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	if not ok:failures+=1;push_error("FAIL: "+label)
func run()->void:
	var world:=World.new(194,1,64,World.Profile.TOWN_ID)
	var chosen:Dictionary={}
	for radius in range(2,33):
		if not chosen.is_empty():break
		for x in range(-radius,radius+1):
			for z in range(-radius,radius+1):
				for lot in world.generate(Vector2i(x,z)).buildings:
					if lot.get("external_asset","")=="vinish_fuel":chosen=lot;break
				if not chosen.is_empty():break
			if not chosen.is_empty():break
	check(not chosen.is_empty(),"natural fuel parcel")
	if chosen.is_empty():quit(1);return
	check(chosen.id.ends_with(":10"),"stable fuel ID")
	var p:=Presenter.new()
	root.add_child(p)
	p.setup(world)
	p.sync_at(chosen.position,25)
	var chunk:Node3D=p.presented.get(chosen.cell)
	var station:Node3D
	if chunk!=null:
		for child in chunk.get_children():
			if child.get_meta("building_id","")==chosen.id:station=child;break
	check(is_instance_valid(station) and station.get_meta("walkable_forecourt",false),"real imported open shell")
	if not is_instance_valid(station) or not station.get_meta("walkable_forecourt",false):quit(1);return
	var rects:Array=station.get_meta("forecourt_obstacles",[])
	check(not rects.is_empty(),"solid pumps and walls")
	var zombies:=Zombies.new()
	root.add_child(zombies)
	zombies.setup(world,p)
	zombies.update_obstacles()
	var open_count:int=0
	var blocked_count:int=0
	var cross:bool=false
	var bounds:=Rect2(chosen.position-chosen.footprint*0.5,chosen.footprint)
	for rect in rects:
		check(zombies.routes.blocked_point(rect.get_center()),"NPC blocker agrees with physics")
	for x in range(1,20):
		for z in range(1,20):
			var at:Vector2=bounds.position+bounds.size*Vector2(x/20.0,z/20.0)
			if zombies.routes.blocked_point(at):blocked_count+=1
			else:open_count+=1
	# A continuous approach from a parcel edge into its central region.
	for i in range(1,20):
		var a:Vector2=bounds.position+Vector2(bounds.size.x*i/20.0,0.15)
		var b:Vector2=a+Vector2(0,bounds.size.y*0.60)
		if zombies.routes.clear_line(a,b):cross=true
		a=bounds.position+Vector2(0.15,bounds.size.y*i/20.0)
		b=a+Vector2(bounds.size.x*0.60,0)
		if zombies.routes.clear_line(a,b):cross=true
	check(open_count>blocked_count,"majority of parcel walkable")
	check(cross,"clear pedestrian corridor")
	var roofs:Array=station.get_meta("forecourt_roofs",[])
	check(not roofs.is_empty(),"independent overhead canopy")
	await physics_frame
	await physics_frame
	var space:PhysicsDirectSpaceState3D=station.get_world_3d().direct_space_state
	var hits:int=0
	for rect in rects:
		var local:Vector2=p.origin.to_local(rect.get_center())
		var y:float=chosen.floor_y+1.0
		var query:=PhysicsRayQueryParameters3D.create(Vector3(local.x-0.05,y,local.y),Vector3(local.x+0.05,y,local.y))
		query.hit_from_inside=true
		var result:Dictionary=space.intersect_ray(query)
		if not result.is_empty() and result.collider.get_meta("kind","")=="FuelObstacle":hits+=1
	check(hits==rects.size(),"physical obstacle ray confirmation")
	var supplies:=Supplies.new()
	supplies.sync(world.active,p.presented,194)
	check(supplies.active.has(chosen.id),"persistent supply site")
	var old:int=supplies.stores[chosen.id].wood
	check(supplies.take(chosen.id,"wood"),"loot")
	p.sync_at(chosen.position+Vector2(160,0),25)
	p.sync_at(chosen.position,25)
	supplies.sync(world.active,p.presented,194)
	check(supplies.stores[chosen.id].wood==old-1,"no refill after streaming")
	print("C3_FORECOURT ",JSON.stringify({"site":chosen.id,"obstacles":rects.size(),"open_samples":open_count,"blocked_samples":blocked_count,"crossing":cross,"physics_hits":hits,"roof_parts":roofs.size(),"failures":failures}))
	zombies.queue_free()
	p.queue_free()
	await process_frame
	quit(0 if failures==0 else 1)
