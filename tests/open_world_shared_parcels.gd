extends SceneTree
const World=preload("res://scripts/open_world/chunk_world.gd")
const Presenter=preload("res://scripts/open_world/terrain/chunk_presenter.gd")
const Probe=preload("res://tools/external_site_probe.gd")
const Supplies=preload("res://scripts/open_world/survivors/supply_sites.gd")
const Zombies=preload("res://scripts/open_world/population/zombie_presenter.gd")
const Parcels=preload("res://scripts/open_world/generation/variable_parcels.gd")
var checks:int=0
var failures:int=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1;push_error("FAIL: "+label)
func count_nodes(p:Node3D,id:String)->int:
	var count:int=0
	for chunk in p.presented.values():
		for child in chunk.get_children():
			if child.get_meta("building_id","")==id:count+=1
	return count
func run()->void:
	var world:=World.new(194,1,64,World.Profile.TOWN_ID)
	var p:=Presenter.new()
	root.add_child(p)
	p.setup(world)
	var z:=Zombies.new()
	root.add_child(z)
	z.setup(world,p)
	var supplies:=Supplies.new()
	for asset in ["vinish_hospital","vinish_fuel"]:
		var lot:Dictionary=Probe.find(world,asset,false)
		check(not lot.is_empty(),"natural full scale "+asset)
		if lot.is_empty():continue
		check(lot.external_scale==1.0 and lot.get("occupied_cells",[]).size()>=2,"model actually crosses a seam")
		if not lot.has("shared_cells"):continue
		for member in lot.shared_cells:
			var data:Dictionary=world.generate(member)
			check(lot in data.buildings,"canonical descriptor visible in member")
			for other in data.buildings:
				if other.id!=lot.id:check(not Parcels.conflicts_generic(other,lot),"clear shared reservation")
		p.sync_at(lot.position,25)
		check(count_nodes(p,lot.id)==1 and p.shared_nodes.has(lot.id),"one physical instance")
		if not p.shared_nodes.has(lot.id):continue
		var node:Node3D=p.shared_nodes[lot.id]
		var instance:int=node.get_instance_id()
		var original_position:Vector3=node.global_position
		check(node.has_node("ExternalHouse"),"actual imported GLB")
		supplies.sync(world.active,p.presented,194)
		check(supplies.active.has(lot.id),"registered supply site")
		if not supplies.active.has(lot.id):continue
		var stock:int=supplies.stores[lot.id].wood
		check(supplies.take(lot.id,"wood"),"one inventory")
		z.update_obstacles()
		if asset=="vinish_fuel":
			check(node.get_meta("walkable_forecourt",false),"open forecourt retained")
		else:check(z.routes.blocked_point(lot.position),"hospital obstacle active")
		var neighbor:Vector2i=lot.cell
		for member in lot.occupied_cells:
			if member!=lot.cell:neighbor=member;break
		var direction:Vector2i=neighbor-lot.cell
		var focus:Vector2=(Vector2(neighbor+direction)+Vector2.ONE*0.5)*32.0
		p.sync_at(focus,25)
		check(not p.presented.has(lot.cell) and p.presented.has(neighbor),"owner unloads while neighbor remains")
		check(p.shared_nodes.has(lot.id) and count_nodes(p,lot.id)==1,"shared shell persists without owner")
		if p.shared_nodes.has(lot.id):
			check(p.shared_nodes[lot.id].get_instance_id()==instance,"same node rehosted without recreation")
			check(p.shared_nodes[lot.id].global_position.is_equal_approx(original_position),"world transform retained")
		supplies.sync(world.active,p.presented,194)
		check(supplies.active.has(lot.id) and supplies.stores[lot.id].wood==stock-1,"inventory persists without owner")
		p.sync_at(lot.position+Vector2(160 if lot.position.x<0 else -160,0),25)
		check(not p.shared_nodes.has(lot.id),"unloaded after last member leaves")
		p.sync_at(lot.position,25)
		check(count_nodes(p,lot.id)==1,"single instance after reload")
		supplies.sync(world.active,p.presented,194)
		check(supplies.stores[lot.id].wood==stock-1,"no duplicate loot")
		var restored:=World.new()
		check(restored.restore(world.snapshot()),"world snapshot restored")
		for member in lot.shared_cells:check(lot in restored.generate(member).buildings,"persistent cross-chunk descriptor")
		print("C7_SHARED ",JSON.stringify({"asset":asset,"id":lot.id,"owner":str(lot.cell),"occupied":lot.occupied_cells.size(),"reserved":lot.shared_cells.size(),"scale":lot.external_scale,"footprint":str(lot.footprint)}))
	print("C7_SHARED_RESULT ",JSON.stringify({"checks":checks,"failures":failures}))
	z.queue_free()
	p.queue_free()
	await process_frame
	quit(0 if failures==0 else 1)
