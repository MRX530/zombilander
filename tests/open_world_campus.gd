extends SceneTree
const World=preload("res://scripts/open_world/chunk_world.gd")
const Layout=preload("res://scripts/open_world/generation/settlement_layout.gd")
const Campus=preload("res://scripts/open_world/generation/campus_layout.gd")
const Parcels=preload("res://scripts/open_world/generation/variable_parcels.gd")
const Metrics=preload("res://scripts/open_world/generation/architectural_scale.gd")
const Presenter=preload("res://scripts/open_world/terrain/chunk_presenter.gd")
const Supplies=preload("res://scripts/open_world/survivors/supply_sites.gd")
const Zombies=preload("res://scripts/open_world/population/zombie_presenter.gd")
const Grid=preload("res://scripts/open_world/core/chunk_coordinates.gd")
var failures:int=0
var checks:int=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error("FAIL: "+label)
func node_for(p:Node3D,lot:Dictionary)->Node3D:
	var chunk:Node3D=p.presented.get(lot.cell)
	if chunk==null:return null
	for node in chunk.get_children():
		if node.get_meta("building_id","")==lot.id:return node
	return null
func run()->void:
	var world:=World.new(194,1,64,World.Profile.TOWN_ID)
	var layout:=Layout.new(194,world.profile)
	var campuses:Dictionary={}
	var counts:Dictionary={}
	var reserved_blocks:int=0
	var preserved_blocks:int=0
	var started:int=Time.get_ticks_msec()
	for x in range(-31,32,4):
		for z in range(-31,32,4):
			var anchor:=Vector2i(x,z)
			if posmod(hash([194,anchor,0xc501]),3)==0:continue
			var pair:Array[Dictionary]=Campus.plan(layout,anchor,{})
			if pair.size()!=2:continue
			var key:String=pair[0].external_asset
			counts[key]=int(counts.get(key,0))+1
			if pair[0].campus_reserved_first:reserved_blocks+=1
			else:preserved_blocks+=1
			if not campuses.has(key):campuses[key]=pair
	var residential:int=int(counts.get("vinish_apartments",0))
	var institutional:int=reserved_blocks+preserved_blocks-residential
	check(residential>0,"at least one apartment complex")
	check(residential<=institutional,"apartments do not exceed all other complex types combined")
	print("C5_SCAN ",JSON.stringify({"types":campuses.keys(),"counts":counts,"residential":residential,"other_complexes":institutional,"reserved_blocks":reserved_blocks,"preserved_r1_blocks":preserved_blocks,"elapsed_ms":Time.get_ticks_msec()-started}))
	var p:=Presenter.new()
	root.add_child(p)
	p.setup(world)
	var zombies:=Zombies.new()
	root.add_child(zombies)
	zombies.setup(world,p)
	var supplies:=Supplies.new()
	for asset in Campus.TYPES:
		check(campuses.has(asset),"campus generated "+asset)
		if not campuses.has(asset):continue
		var pair:Array=campuses[asset]
		var a:Dictionary=pair[0]
		var b:Dictionary=pair[1]
		check(a.campus_id==b.campus_id and a.id!=b.id and a.cell!=b.cell,"shared identity, separate chunks")
		check(a.external_scale==1.0 and b.external_scale==1.0,"full authored scale")
		check(a.campus_seam.is_equal_approx(b.campus_seam),"cross-chunk walkway seam")
		check(maxf(a.campus_bounds.size.x,a.campus_bounds.size.y)>40.0,"large physical complex")
		for lot in pair:
			var data:Dictionary=world.generate(lot.cell)
			check(lot in data.buildings,"actual generator contains module")
			var removed:int=0
			for old in layout.describe_base(lot.cell):
				if old.has("external_asset"):
					# C7 single-shell proposals may move or be omitted rather
					# than shrink. Campus placement is still derived from
					# the exact original C5 reservation.
					for current in data.buildings:
						if current.id==old.id:
							check(current.external_asset==old.external_asset and is_equal_approx(float(current.external_scale),Metrics.factor(current.external_asset)),"retained single-shell identity and normalized scale")
					continue
				var conflict:bool=Campus.conflicts(old,lot)
				for current in data.buildings:
					if current.has("parcel_rect") and Parcels.conflicts_generic(old,current):conflict=true
				if not conflict or old.get("scale_v3",false):
					check(old in data.buildings,"protected or non-conflicting generic lot unchanged")
				else:
					check(not old in data.buildings,"conflicting generic lot excluded from reservation")
					removed+=1
			for other in data.buildings:
				if other.id!=lot.id:check(not Campus.conflicts(other,lot),"no overlapping structures, entrances or courtyards")
			check(data.buildings.size()<=Layout.MAX_BUILDINGS,"bounded chunk building count")
			print("C5_RESERVATION ",JSON.stringify({"asset":asset,"cell":str(lot.cell),"removed_generic":removed,"reserved_first":lot.campus_reserved_first}))
			check(data.buildings==world.generate(lot.cell).buildings,"determinism")
		p.sync_at(a.campus_seam,25)
		var first:=node_for(p,a)
		var second:=node_for(p,b)
		check(is_instance_valid(first) and first.has_node("ExternalHouse"),"wing A imported")
		check(is_instance_valid(second) and second.has_node("ExternalHouse"),"wing B imported")
		if not is_instance_valid(first) or not is_instance_valid(second):continue
		check(first.get_meta("campus_id","")==second.get_meta("campus_id",""),"presenter shared identity")
		zombies.update_obstacles()
		check(zombies.routes.blocked_point(a.position) and zombies.routes.blocked_point(b.position),"solid navigation footprints")
		check(zombies.routes.clear_line(a.campus_hub,b.campus_hub),"walkable cross-chunk link")
		for lot in pair:
			var chunk:Node3D=p.presented[lot.cell]
			for tree in chunk.get_meta("trees",[]):
				check(not Campus.path_contains(lot,tree.position,0.55),"trees clear walkway")
			for prop in chunk.get_meta("roadside_props",[]):
				check(not Campus.path_intersects(lot,prop.rect),"props clear walkway")
		await physics_frame
		await physics_frame
		for lot in pair:
			var local:Vector2=p.origin.to_local(lot.position)
			var query:=PhysicsRayQueryParameters3D.create(Vector3(local.x,lot.floor_y+lot.height+2,local.y),Vector3(local.x,lot.floor_y+0.5,local.y))
			var result:Dictionary=p.get_world_3d().direct_space_state.intersect_ray(query)
			check(not result.is_empty() and result.collider.get_meta("kind","")=="Building","real physics wing")
		supplies.sync(world.active,p.presented,194)
		check(supplies.active.has(a.id) and supplies.active.has(b.id),"independent registered interiors")
		if not supplies.active.has(a.id) or not supplies.active.has(b.id):continue
		var stock_a:int=supplies.stores[a.id].wood
		var stock_b:int=supplies.stores[b.id].wood
		check(supplies.take(a.id,"wood"),"wing A loot")
		var delta:Vector2=Vector2(b.cell-a.cell)
		p.sync_at(a.position-delta*32.0,25)
		check(p.presented.has(a.cell) and not p.presented.has(b.cell),"independent partial streaming")
		p.sync_at(a.campus_seam,25)
		supplies.sync(world.active,p.presented,194)
		check(is_instance_valid(node_for(p,a)) and is_instance_valid(node_for(p,b)),"both wings return")
		check(supplies.stores[a.id].wood==stock_a-1 and supplies.stores[b.id].wood==stock_b,"no duplicate loot or cross-wing reset")
		var restored:=World.new()
		check(restored.restore(world.snapshot()),"world restored")
		check(a in restored.generate(a.cell).buildings and b in restored.generate(b.cell).buildings,"persistent wing descriptors")
		print("C5_CAMPUS ",JSON.stringify({"asset":asset,"id":a.campus_id,"width":a.campus_bounds.size.x,"depth":a.campus_bounds.size.y,"height":a.height,"cells":[str(a.cell),str(b.cell)],"scale":a.external_scale}))
	print("C5_RESULT ",JSON.stringify({"checks":checks,"failures":failures,"types":campuses.size()}))
	zombies.queue_free()
	p.queue_free()
	await process_frame
	quit(0 if failures==0 else 1)
