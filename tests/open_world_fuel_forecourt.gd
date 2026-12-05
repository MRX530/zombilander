extends SceneTree
const World=preload("res://scripts/open_world/chunk_world.gd")
const Presenter=preload("res://scripts/open_world/terrain/chunk_presenter.gd")
const Zombies=preload("res://scripts/open_world/population/zombie_presenter.gd")
const Supplies=preload("res://scripts/open_world/survivors/supply_sites.gd")
const Routes=preload("res://scripts/open_world/navigation/local_routes.gd")
const Probe=preload("res://tools/external_site_probe.gd")
const Grade=preload("res://scripts/open_world/terrain/foundation_grade.gd")
var failures:int=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	if not ok:failures+=1;push_error("FAIL: "+label)
func run()->void:
	var world:=World.new(194,1,64,World.Profile.TOWN_ID)
	var chosen:Dictionary=Probe.find(world,"vinish_fuel")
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
	# Confirm the reserved physical apron is level across all occupied
	# chunks, with actual terrain collider contact at unblocked locations.
	var grade_samples:int=0
	var grade_hits:int=0
	var min_y:float=INF
	var max_y:float=-INF
	for x in range(2,19):
		for z in range(2,19):
			var at:Vector2=bounds.position+bounds.size*Vector2(x/20.0,z/20.0)
			if zombies.routes.blocked_point(at):continue
			var cell:Vector2i=World.cell_at(at)
			var ground_chunk:Node3D=p.presented.get(cell)
			if ground_chunk==null:continue
			var y:float=Grade.chunk_height(ground_chunk,p.field,at)
			min_y=minf(min_y,y)
			max_y=maxf(max_y,y)
			grade_samples+=1
			var point:Vector2=p.origin.to_local(at)
			var ray:=PhysicsRayQueryParameters3D.create(Vector3(point.x,y+0.5,point.y),Vector3(point.x,y-0.5,point.y))
			var ground_hit:Dictionary=space.intersect_ray(ray)
			if not ground_hit.is_empty() and ground_hit.collider.get_parent()==ground_chunk and absf(float(ground_hit.position.y)-y)<0.035:grade_hits+=1
	check(chosen.get("forecourt_grade",false) and grade_samples>0 and max_y-min_y<0.10,"level forecourt across occupied chunks")
	check(grade_hits==grade_samples,"real physical apron matches surface")
	# Compare the two independent chunk meshes at every shared border
	# sample, reading the actual edge vertices (not an analytic estimate).
	var seam_samples:int=0
	var seam_error:float=0.0
	for member in chosen.shared_cells:
		for direction in [Vector2i.RIGHT,Vector2i.DOWN]:
			var neighbor:Vector2i=member+direction
			if neighbor not in chosen.shared_cells:continue
			var a:Node3D=p.presented.get(member)
			var b:Node3D=p.presented.get(neighbor)
			if a==null or b==null:continue
			var ta:Dictionary=a.get_meta("grade_tiles",{})
			var tb:Dictionary=b.get_meta("grade_tiles",{})
			for segment in range(16):
				var ka:=Vector2i(15,segment) if direction==Vector2i.RIGHT else Vector2i(segment,15)
				var kb:=Vector2i(0,segment) if direction==Vector2i.RIGHT else Vector2i(segment,0)
				for j in range(5):
					var offset:Vector2=Vector2(32.0,segment*2.0+j*0.5) if direction==Vector2i.RIGHT else Vector2(segment*2.0+j*0.5,32.0)
					var at:Vector2=Vector2(member)*32.0+offset
					var base:float=Grade.base_height(p.field,at)
					var ia:int=j*5+4 if direction==Vector2i.RIGHT else 20+j
					var ib:int=j*5 if direction==Vector2i.RIGHT else j
					var ya:float=ta[ka][ia] if ta.has(ka) else base
					var yb:float=tb[kb][ib] if tb.has(kb) else base
					seam_error=maxf(seam_error,absf(ya-yb))
					seam_samples+=1
	check(seam_samples>0 and seam_error<0.001,"continuous physical terrain across seams")
	print("C7_FUEL_GRADE ",JSON.stringify({"samples":grade_samples,"physics_hits":grade_hits,"relief":max_y-min_y,"seam_samples":seam_samples,"seam_error":seam_error}))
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
	if not supplies.active.has(chosen.id):quit(1);return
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
