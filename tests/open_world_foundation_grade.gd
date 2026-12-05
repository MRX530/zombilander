extends SceneTree
const World=preload("res://scripts/open_world/chunk_world.gd")
const Presenter=preload("res://scripts/open_world/terrain/chunk_presenter.gd")
const Probe=preload("res://tools/external_site_probe.gd")
const Grade=preload("res://scripts/open_world/terrain/foundation_grade.gd")
const Foot=preload("res://scripts/open_world/terrain/foundation_footprint.gd")
const Trim=preload("res://scripts/open_world/terrain/foundation_trim.gd")
const Builder=preload("res://scripts/open_world/terrain/chunk_mesh.gd")
const Catalog=preload("res://scripts/open_world/generation/external_building_catalog.gd")
const Campus=preload("res://scripts/open_world/generation/campus_layout.gd")
var checks:int=0
var failures:int=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1;push_error("FAIL: "+label)
func run()->void:
	var world:=World.new(194,1,64,World.Profile.TOWN_ID)
	var p:=Presenter.new()
	root.add_child(p)
	p.setup(world)
	var targets:Array=[]
	for id in ["vinish_boarded_house","vinish_fuel"]+Catalog.IDS+Catalog.C4_IDS:
		targets.append([id,false])
	for id in Campus.TYPES:targets.append([id,true])
	var improved:int=0
	var total_samples:int=0
	for target in targets:
		var lot:Dictionary=Probe.find(world,target[0],target[1])
		check(not lot.is_empty(),"natural site "+str(target))
		if lot.is_empty():continue
		var data:Dictionary=world.generate(lot.cell)
		var mesh:Dictionary=Builder.build(p.field,lot.cell,p.regions,p.roads,world.profile,data.buildings)
		var again:Dictionary=Builder.build(p.field,lot.cell,p.regions,p.roads,world.profile,data.buildings)
		check(mesh==again,"deterministic mesh "+str(target))
		var tiles:Dictionary=mesh.get("grade_tiles",{})
		var stats:Dictionary=mesh.get("grade_stats",{})
		var origin:Vector2=mesh.origin
		var border_ok:bool=true
		var safe:bool=true
		var shared_fuel:Array[Dictionary]=[]
		for candidate in data.buildings:
			if candidate.get("forecourt_grade",false):shared_fuel.append(candidate)
		for tile in tiles:
			var heights:PackedFloat32Array=tiles[tile]
			for z in range(5):
				for x in range(5):
					var at:Vector2=origin+Vector2(tile)*2.0+Vector2(x,z)*0.5
					var base:float=Grade.base_height(p.field,at)
					var lift:float=heights[z*5+x]-base
					safe=safe and lift>=-0.0001 and lift<=Grade.MAX_LIFT+0.0001
					var local:Vector2=at-origin
					if minf(minf(local.x,local.y),minf(32.0-local.x,32.0-local.y))<0.01:
						var expected:float=Grade.height_for(at,base,origin,shared_fuel,[],p.roads)
						border_ok=border_ok and absf(heights[z*5+x]-expected)<0.0001
					if p.roads.distance_at(at.x,at.y)<=5.0:safe=safe and absf(lift)<0.0001
		check(safe and border_ok,"road, height and chunk-boundary protection")
		p.sync_at(lot.position,25)
		var chunk:Node3D=p.presented.get(lot.cell)
		check(chunk!=null and chunk.get_meta("grade_tiles",{})==tiles,"streamed grade matches geometry")
		if chunk==null:continue
		var house:Node3D
		for child in chunk.get_children():
			if child.get_meta("building_id","")==lot.id:house=child;break
		check(is_instance_valid(house) and house.has_node("ExternalFoundation") and house.has_node("ExternalHouse"),"original shell and foundation remain")
		if not is_instance_valid(house):continue
		check(is_equal_approx(house.position.y,float(lot.floor_y)),"floor elevation unchanged")
		var support:Rect2=house.get_meta("foundation_support",Rect2())
		var wall:Rect2=Foot.local_rect(lot)
		check(wall.encloses(support) and support.size.x>0.0 and support.size.y>0.0,"foundation entirely inside actual wall footprint")
		var visual:MeshInstance3D=house.get_node("ExternalFoundation")
		var visual_rect:=Rect2(Vector2(visual.position.x,visual.position.z)-Vector2(visual.scale.x,visual.scale.z)*0.5,Vector2(visual.scale.x,visual.scale.z))
		check(visual_rect.is_equal_approx(support),"actual support mesh matches footprint and offset")
		var trimmed:Dictionary=house.get_meta("foundation_trim",{})
		if Trim.SLABS.has(target[0]):
			check(not trimmed.is_empty() and int(trimmed.get("selected",0))>0 and float(trimmed.get("before",0.0))>0.0 and float(trimmed.get("after",1.0))<0.001,"authored slab corrected at source geometry")
		print("C6_SUPPORT ",JSON.stringify({"asset":target[0],"campus":target[1],"lot_size":str(lot.footprint),"wall_size":str(wall.size),"offset":str(wall.get_center()),"support":str(support),"trim":trimmed}))
		await physics_frame
		await physics_frame
		var before:float=0.0
		var after:float=0.0
		var samples:int=0
		var physics_ok:bool=true
		var rect:Rect2=Grade.rect_for(lot)
		for i in range(1,10):
			var u:float=float(i)/10.0
			for at in [Vector2(rect.position.x-0.15,lerpf(rect.position.y,rect.end.y,u)),Vector2(rect.end.x+0.15,lerpf(rect.position.y,rect.end.y,u)),Vector2(lerpf(rect.position.x,rect.end.x,u),rect.position.y-0.15),Vector2(lerpf(rect.position.x,rect.end.x,u),rect.end.y+0.15)]:
				var base:float=Grade.base_height(p.field,at)
				var sample_chunk:Node3D=p.presented.get(World.cell_at(at),chunk)
				var y:float=Grade.chunk_height(sample_chunk,p.field,at)
				before+=maxf(0.0,Foot.contact_y(lot)-base)
				after+=maxf(0.0,Foot.contact_y(lot)-y)
				samples+=1
				if y<=base+0.02:continue
				var local:Vector2=p.origin.to_local(at)
				var query:=PhysicsRayQueryParameters3D.create(Vector3(local.x,y+2.0,local.y),Vector3(local.x,y-0.10,local.y))
				var hit:Dictionary=p.get_world_3d().direct_space_state.intersect_ray(query)
				if hit.is_empty():physics_ok=false
				elif hit.collider.get_parent()==chunk and not is_equal_approx(float(hit.position.y),y):physics_ok=physics_ok and absf(float(hit.position.y)-y)<0.035
		check(physics_ok,"real terrain collision agrees with grade samples")
		check(after<=before+0.001,"foundation exposure never increased")
		if after<before-0.10:improved+=1
		total_samples+=samples
		print("C6_FOUNDATION ",JSON.stringify({"asset":target[0],"campus":target[1],"site":lot.id,"before_mean":before/samples,"after_mean":after/samples,"samples":samples,"stats":stats}))
	check(improved>=10,"grade improves most imported sites")
	print("C6_RESULT ",JSON.stringify({"checks":checks,"failures":failures,"sites":targets.size(),"improved":improved,"samples":total_samples}))
	p.queue_free()
	await process_frame
	quit(0 if failures==0 else 1)
