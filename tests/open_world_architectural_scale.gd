extends SceneTree
const World=preload("res://scripts/open_world/chunk_world.gd")
const Layout=preload("res://scripts/open_world/generation/settlement_layout.gd")
const Catalog=preload("res://scripts/open_world/generation/external_building_catalog.gd")
const Metrics=preload("res://scripts/open_world/generation/architectural_scale.gd")
const Parcels=preload("res://scripts/open_world/generation/variable_parcels.gd")
const Campus=preload("res://scripts/open_world/generation/campus_layout.gd")
const Probe=preload("res://tools/external_site_probe.gd")
const Foot=preload("res://scripts/open_world/terrain/foundation_footprint.gd")
const Player=preload("res://scripts/open_world/exploration_player.gd")
var checks:int=0
var failures:int=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1;push_error("FAIL: "+label)
func run()->void:
	var world:=World.new(194,1,64,World.Profile.TOWN_ID)
	var layout:=Layout.new(194,world.profile)
	var actor:=Player.new()
	root.add_child(actor)
	actor.setup()
	check(is_equal_approx(float(actor.get_child(0).shape.height),Metrics.ACTOR_HEIGHT),"unchanged 1.75m physical actor")
	var ids:Array=["vinish_boarded_house","vinish_fuel"]+Catalog.IDS+Catalog.C4_IDS
	for id in ids:
		var lot:Dictionary=Probe.find(world,id,false)
		check(not lot.is_empty(),"normalized natural site "+str(id))
		if lot.is_empty():continue
		var scale:float=Metrics.factor(id)
		var data:Dictionary=world.generate(lot.cell)
		check(is_equal_approx(float(lot.external_scale),scale) and scale>=1.0,"fixed asset scale, never undersized")
		check(lot.has("parcel_rect") and lot.has("parcel_access"),"variable parcel and approach")
		if not lot.has("parcel_rect"):continue
		var source:Vector3=Parcels.size_for(id)*scale
		var expected:=Vector2(source.z,source.x) if absf(lot.facing.x)>0.5 else Vector2(source.x,source.z)
		check(lot.footprint.is_equal_approx(expected),"exact normalized envelope")
		check(lot.parcel_rect.encloses(Parcels.envelope(lot)),"parcel encloses model")
		if lot.has("shared_cells"):
			check(lot.occupied_cells.size()>=2 and lot.cell in lot.shared_cells,"true multi-chunk shell")
			for member in lot.shared_cells:
				var neighbor:Dictionary=world.generate(member)
				check(lot in neighbor.buildings,"same canonical descriptor in every reserved chunk")
				for other in neighbor.buildings:
					if other.id!=lot.id:check(not Parcels.conflicts_generic(other,lot),"neighbor reservation clear")
		else:check(Rect2(Vector2(lot.cell)*32.0,Vector2.ONE*32.0).encloses(lot.parcel_rect),"single-shell owner bound")
		check(data.buildings==world.generate(lot.cell).buildings,"stable deterministic plan")
		for other in data.buildings:
			if other.id==lot.id:continue
			check(not Parcels.conflicts_generic(other,lot),"no conflicting neighbor or approach")
			check(not Campus.path_intersects(other,lot.parcel_rect),"parcel clear of neighbor path")
		if Metrics.DOORS.has(id):
			check(Metrics.door_height(id)>=Metrics.MIN_DOOR_HEIGHT-0.00001,"measured door at least 2.10m")
			check(float(Metrics.DOORS[id][0])*scale>=0.90-0.00001,"measured door at least 0.90m wide")
		var wall:Rect2=Foot.world_rect(lot)
		print("C7_SCALE ",JSON.stringify({"asset":id,"id":lot.id,"scale":scale,"height":lot.height,"wall_m2":wall.get_area(),"wall_width":wall.size.x,"wall_depth":wall.size.y,"parcel_m2":lot.parcel_rect.get_area(),"door_m":Metrics.door_height(id),"measured_door":Metrics.DOORS.has(id),"actor_m":Metrics.ACTOR_HEIGHT,"occupied_chunks":lot.get("occupied_cells",[lot.cell]).size()}))
	for id in Campus.TYPES:
		var campus:Dictionary=Probe.find(world,id,true)
		check(not campus.is_empty() and is_equal_approx(float(campus.get("external_scale",0.0)),1.0),"existing campus remains authored scale "+str(id))
	print("C7_RESULT ",JSON.stringify({"checks":checks,"failures":failures,"assets":ids.size(),"measured_entrances":Metrics.DOORS.size()}))
	actor.queue_free()
	await process_frame
	quit(0 if failures==0 else 1)
