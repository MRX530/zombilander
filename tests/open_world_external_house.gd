extends SceneTree
const World=preload("res://scripts/open_world/chunk_world.gd")
const Presenter=preload("res://scripts/open_world/terrain/chunk_presenter.gd")
const Supplies=preload("res://scripts/open_world/survivors/supply_sites.gd")
const Roads=preload("res://scripts/open_world/generation/road_network.gd")
const External=preload("res://scripts/open_world/terrain/external_house.gd")
const Catalog=preload("res://scripts/open_world/generation/external_building_catalog.gd")
var failures:int=0
var checks:int=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error("FAIL: "+label)
func find_house(p:Node3D,site:String)->Node3D:
	for chunk in p.presented.values():
		for node in chunk.get_children():
			if node.get_meta("building_id","")==site:return node
	return null
func run()->void:
	var world:=World.new(194,1,64,World.Profile.TOWN_ID)
	var chosen:Dictionary={}
	var target:String="vinish_boarded_house"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--asset="):target=arg.trim_prefix("--asset=")
	var path:String=External.ASSET if target=="vinish_boarded_house" else Catalog.asset_path(target)
	check(ResourceLoader.exists(path),"target asset imported")
	if not ResourceLoader.exists(path):quit(1);return
	var expected_slot:int=8 if target=="vinish_boarded_house" else int(Catalog.ITEMS.get(target,{}).get("slot",9))
	for radius in range(2,33):
		if not chosen.is_empty():break
		for x in range(-radius,radius+1):
			for z in range(-radius,radius+1):
				var cell:=Vector2i(x,z)
				if not world.permits(cell) or maxi(absi(x),absi(z))!=radius:continue
				var data:Dictionary=world.generate(cell)
				for lot in data.get("buildings",[]):
					if lot.get("external_asset","")!=target or lot.has("campus_id"):continue
					check(world.generate(cell).buildings==data.buildings,"deterministic generation")
					check(lot.id.ends_with(":%d" % expected_slot),"reserved stable ID")
					var rect:=Rect2(lot.position-lot.footprint*0.5,lot.footprint)
					for other in data.buildings:
						if other.id!=lot.id:check(not rect.grow(0.35).intersects(Rect2(other.position-other.footprint*0.5,other.footprint)),"clearance")
					chosen=lot
					break
				if not chosen.is_empty():break
			if not chosen.is_empty():break
	check(not chosen.is_empty(),"external parcel generated")
	if chosen.is_empty():quit(1);return
	var p:=Presenter.new()
	root.add_child(p)
	p.setup(world)
	p.sync_at(chosen.position,25)
	var house:=find_house(p,chosen.id)
	check(is_instance_valid(house),"natural streamed building")
	if is_instance_valid(house):
		check(house.has_node("ExternalHouse") and house.get_meta("external_asset","")==chosen.external_asset,"real imported shell")
		var bodies:=house.find_children("*","StaticBody3D",true,false)
		check(bodies.size()==1,"single solid exterior collider")
		if bodies.size()==1:
			var shape:CollisionShape3D=bodies[0].get_child(0)
			check(shape.shape is BoxShape3D and is_equal_approx(shape.shape.size.x,chosen.footprint.x) and is_equal_approx(shape.shape.size.z,chosen.footprint.y),"collision covers footprint")
		check(is_equal_approx(house.position.y,chosen.floor_y),"foundation elevation")
	var supplies:=Supplies.new()
	supplies.sync(world.active,p.presented,194)
	check(supplies.active.has(chosen.id),"site registered")
	if supplies.active.has(chosen.id):
		check(not supplies.active[chosen.id].regional_house,"closed shell uses instanced interior")
		check(supplies.entry_nearby(supplies.active[chosen.id].position)==chosen.id,"usable interaction approach")
		var old:int=supplies.stores[chosen.id].wood
		check(supplies.take(chosen.id,"wood"),"loot works")
		var away:Vector2=chosen.position+Vector2(-160 if chosen.position.x>0 else 160,0)
		p.sync_at(away,25)
		p.sync_at(chosen.position,25)
		supplies.sync(world.active,p.presented,194)
		check(is_instance_valid(find_house(p,chosen.id)),"shell streams back")
		check(supplies.stores[chosen.id].wood==old-1,"loot does not refill")
	var saved:=world.snapshot()
	var restored:=World.new()
	check(restored.restore(saved),"world restore")
	restored.load_cell(chosen.cell)
	check(chosen in restored.active[chosen.cell].buildings,"same descriptor after save restore")
	print("C1_INTEGRATION ",JSON.stringify({"asset":target,"checks":checks,"failures":failures,"site":chosen.id,"position":str(chosen.position)}))
	p.queue_free()
	await process_frame
	quit(0 if failures==0 else 1)
