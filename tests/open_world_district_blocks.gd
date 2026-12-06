extends SceneTree
const World=preload("res://scripts/open_world/chunk_world.gd")
const Layout=preload("res://scripts/open_world/generation/settlement_layout.gd")
const District=preload("res://scripts/open_world/generation/district_blocks.gd")
const Urban=preload("res://scripts/open_world/generation/urban_blocks.gd")
const Presenter=preload("res://scripts/open_world/terrain/chunk_presenter.gd")
const Zombies=preload("res://scripts/open_world/population/zombie_presenter.gd")
const Supplies=preload("res://scripts/open_world/survivors/supply_sites.gd")
const Prediction=preload("res://scripts/open_world/streaming/chunk_prediction.gd")
var checks:int=0
var failures:int=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1;push_error("FAIL: "+label)
func run()->void:
	var world:=World.new(194,1,64,World.Profile.TOWN_ID)
	var layout:=Layout.new(194,world.profile)
	var plans:Array[Dictionary]=[]
	var total:int=0
	var started:int=Time.get_ticks_msec()
	for x in range(-8,8):
		for z in range(-8,8):
			var plan:Dictionary=District.plan(layout,Vector2i(x,z))
			if plan.is_empty():continue
			plans.append(plan)
			total+=plan.lots.size()
	check(plans.size()>0 and total>=3,"natural street-first district")
	print("C7_DISTRICT_SCAN ",JSON.stringify({"districts":plans.size(),"lots":total,"elapsed_ms":Time.get_ticks_msec()-started}))
	var p:=Presenter.new()
	root.add_child(p)
	p.setup(world)
	var z:=Zombies.new()
	root.add_child(z)
	z.setup(world,p)
	var supplies:=Supplies.new()
	for i in range(mini(plans.size(),3)):
		var plan:Dictionary=plans[i]
		var street:Dictionary=plan.street
		check(street.width==5.0 and street.rect.get_area()>250.0,"metric local street")
		check(layout.roads.distance_at(street.start.x,street.start.y)<=4.5,"connected to public road")
		for member in plan.cells:
			var data:Dictionary=world.generate(member)
			check(data.buildings.size()<=Layout.MAX_BUILDINGS,"bounded cell capacity")
			check(data==world.generate(member),"deterministic cell")
			for old in layout.describe_frontage(member):
				if District.protected(old) or not District.affected(old,plan):check(old in data.buildings,"prior protected or unaffected building unchanged")
				else:check(not old in data.buildings,"conflicting generic parcel reserved out")
			for lot in plan.lots:
				if member in lot.shared_cells:check(lot in data.buildings,"canonical district lot")
			if member in Urban.cells_for(street.rect.grow(0.75)):check(street in data.secondary_streets,"canonical street")
		p.sync_at(street.rect.get_center(),25)
		var area:float=0.0
		for member in Urban.cells_for(street.rect.grow(0.75)):
			var chunk:Node3D=p.presented.get(member)
			check(chunk!=null,"street member presented")
			if chunk==null:continue
			for piece in chunk.get_meta("secondary_street_pieces",[]):
				if piece.id==street.id:area+=piece.rect.get_area()
			for tree in chunk.get_meta("trees",[]):check(not street.rect.grow(0.55).has_point(tree.position),"tree clear of road")
			for prop in chunk.get_meta("roadside_props",[]):
				if prop.solid:check(not street.rect.intersects(prop.rect),"solid prop clear of road")
			for key in chunk.get_meta("cover_data",{}):
				for item in chunk.get_meta("cover_data")[key]:check(not street.rect.has_point(item.position),"ground cover clear of road")
		check(absf(area-street.rect.get_area())<0.01,"continuous actual street mesh coverage")
		z.update_obstacles()
		check(z.routes.clear_line(street.start,street.end),"unblocked continuous road route")
		await physics_frame
		await physics_frame
		var space:PhysicsDirectSpaceState3D=p.get_world_3d().direct_space_state
		for sample in range(52):
			var at:Vector2=street.start.lerp(street.end,float(sample)/51.0)
			var local:Vector2=p.origin.to_local(at)
			var y:float=p.surface_height_at(at)
			var ray:=PhysicsRayQueryParameters3D.create(Vector3(local.x,y+2.0,local.y),Vector3(local.x,y-2.0,local.y))
			var hit:Dictionary=space.intersect_ray(ray)
			check(not hit.is_empty() and absf(float(hit.position.y)-y)<0.18,"physical road ground")
		for lot in plan.lots:
			p.sync_at(lot.position,25)
			z.update_obstacles()
			supplies.sync(world.active,p.presented,194)
			check(p.shared_nodes.has(lot.id),"real district building")
			check(supplies.active.has(lot.id),"registered independent inventory")
			var start:Vector2=lot.urban_door+lot.facing*0.8
			var curb:Vector2=lot.urban_curb
			check(z.routes.clear_line(start,curb),"clear house approach")
			check(z.routes.clear_line(curb,curb+lot.facing*2.0),"entry joins street")
		var restored:=World.new()
		check(restored.restore(world.snapshot()),"world restored")
		for lot in plan.lots:check(lot in restored.generate(lot.cell).buildings,"district persists")
		var first:Dictionary=plan.lots[0]
		var prepared:Dictionary=Prediction.prepare(194,first.cell,world.profile)
		for tree in prepared.trees:check(not street.rect.has_point(tree.position),"prediction excludes road trees")
		print("C7_DISTRICT ",JSON.stringify({"id":street.id,"lots":plan.lots.size(),"cells":plan.cells.size(),"road_m":street.start.distance_to(street.end),"area":area}))
	print("C7_DISTRICT_RESULT ",JSON.stringify({"checks":checks,"failures":failures,"districts":plans.size(),"lots":total}))
	z.queue_free()
	p.queue_free()
	await process_frame
	quit(0 if failures==0 else 1)
