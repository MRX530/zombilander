extends SceneTree
const World=preload("res://scripts/open_world/chunk_world.gd")
const Layout=preload("res://scripts/open_world/generation/settlement_layout.gd")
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
	var lots:Array[Dictionary]=[]
	var blocks:Dictionary={}
	var identities:Dictionary={}
	var started:int=Time.get_ticks_msec()
	for x in range(-8,8):
		for z in range(-8,8):
			var block:=Vector2i(x,z)
			for lot in Urban.drafts(layout,block):
				if not Urban.accepts(layout,lot):continue
				check(not identities.has(lot.id),"unique frontage site")
				identities[lot.id]=true
				blocks[block]=true
				lots.append(lot)
	check(lots.size()>0,"actual multi-chunk urban infill")
	print("C7_URBAN_SCAN ",JSON.stringify({"blocks":blocks.size(),"lots":lots.size(),"elapsed_ms":Time.get_ticks_msec()-started}))
	var p:=Presenter.new()
	root.add_child(p)
	p.setup(world)
	var zombies:=Zombies.new()
	root.add_child(zombies)
	zombies.setup(world,p)
	var supplies:=Supplies.new()
	for i in range(mini(lots.size(),8)):
		var lot:Dictionary=lots[i]
		check(lot.occupied_cells.size()>=2,"building genuinely spans terrain sectors")
		check(lot.footprint.x*lot.footprint.y>=80.0,"fixed metric footprint")
		check(Urban.block_at(lot.position)==lot.urban_block,"road-defined block identity")
		check(layout.roads.distance_at(lot.urban_curb.x,lot.urban_curb.y)<=4.5,"access joins existing shoulder")
		for cell in lot.shared_cells:
			var final:Array[Dictionary]=layout.describe(cell)
			check(lot in final,"canonical descriptor in every member")
			check(final.size()<=Layout.MAX_BUILDINGS,"bounded cell capacity")
			for old in layout.describe_approved(cell):check(old in final,"all prior buildings unchanged")
			check(final==layout.describe(cell),"order-independent layout")
		p.sync_at(lot.position,25)
		check(p.shared_nodes.has(lot.id),"unique physical streamed shell")
		if not p.shared_nodes.has(lot.id):continue
		var count:int=0
		var area:float=0.0
		for cell in lot.shared_cells:
			var chunk:Node3D=p.presented.get(cell)
			if chunk==null:continue
			for child in chunk.get_children():
				if child.get_meta("building_id","")==lot.id:count+=1
			for piece in chunk.get_meta("urban_access_pieces",[]):
				if piece.id==lot.id:area+=piece.rect.get_area()
			for tree in chunk.get_meta("trees",[]):
				check(not lot.urban_access.grow(0.55).has_point(tree.position),"trees clear frontage access")
			for prop in chunk.get_meta("roadside_props",[]):
				if prop.solid:check(not lot.urban_access.intersects(prop.rect),"solid props clear frontage access")
		check(count==1,"one building node")
		check(absf(area-lot.urban_access.get_area())<0.01,"complete clipped access surface")
		zombies.update_obstacles()
		var start:Vector2=lot.urban_door+lot.facing*0.8
		check(zombies.routes.clear_line(start,lot.urban_curb),"direct NPC path to public road")
		supplies.sync(world.active,p.presented,194)
		check(supplies.active.has(lot.id),"one registered usable site")
		if supplies.active.has(lot.id):
			var stock:int=supplies.stores[lot.id].wood
			check(supplies.take(lot.id,"wood"),"loot")
			p.sync_at(lot.position+Vector2(160 if lot.position.x<0 else -160,0),25)
			p.sync_at(lot.position,25)
			supplies.sync(world.active,p.presented,194)
			check(supplies.stores[lot.id].wood==stock-1,"persistent stock after streaming")
		var restored:=World.new()
		check(restored.restore(world.snapshot()),"restore world")
		check(lot in restored.generate(lot.cell).buildings,"same parcel after restore")
		var prepared:Dictionary=Prediction.prepare(194,lot.cell,world.profile)
		check(not prepared.is_empty(),"prediction path generates geometry")
		print("C7_URBAN ",JSON.stringify({"id":lot.id,"block":str(lot.urban_block),"kind":lot.kind,"footprint":str(lot.footprint),"parcel_m2":lot.parcel_rect.get_area(),"access_m2":lot.urban_access.get_area(),"occupied_chunks":lot.occupied_cells.size()}))
	print("C7_URBAN_RESULT ",JSON.stringify({"checks":checks,"failures":failures,"lots":lots.size(),"sampled":mini(lots.size(),8)}))
	zombies.queue_free()
	p.queue_free()
	await process_frame
	quit(0 if failures==0 else 1)
