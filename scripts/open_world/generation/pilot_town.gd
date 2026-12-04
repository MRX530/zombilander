extends RefCounted
## Pilot town on the corridor through the starting junction. Each parcel and
## its foundation are owned by one sector, including the larger landmarks.
const Grid = preload("res://scripts/open_world/core/chunk_coordinates.gd")
const Roads = preload("res://scripts/open_world/generation/road_network.gd")
const Heights = preload("res://scripts/open_world/terrain/height_field.gd")
const SPEC = preload("res://resources/open_world/scale_v3.tres")
const AREA := Rect2i(-3,-1,7,3)
const PARK_CELL := Vector2i(1,-1)
const CHURCH_CELL := Vector2i(1,1)
const SHOP_CELL := Vector2i.ZERO
const SITE_ID := "settlement:junction:0:0"
var seed_value: int
var roads: Roads
var field: Heights

func _init(seed_input: int,road_field: Roads,heights: Heights) -> void:
	seed_value = seed_input
	roads = road_field
	field = heights

func describe(cell: Vector2i) -> Array[Dictionary]:
	var lots: Array[Dictionary] = []
	if cell==PARK_CELL: return lots
	if cell==CHURCH_CELL:
		add_lot(lots,cell,0,"church",0,48.0,1.0,15.0)
		return lots
	if cell==SHOP_CELL:
		# Keep one corner store. Try the opposite frontage if the seed bends
		# either road into the first candidate's clearance.
		for along in [4.55,27.45,5.35,26.65,4.0,28.0]:
			for side in [1.0,-1.0]:
				add_lot(lots,cell,0,"shop",0,along,side,2.1)
				if not lots.is_empty(): return lots
		return lots
	# Deeper rows exist only on the approachable sides of the pilot.
	if cell.y==-1 or cell.y==1:
		if cell.x==0 or cell.x==1: return lots
		add_lot(lots,cell,0,"house",1,float(cell.x)*32.0+16.0,signf(cell.y),12.8)
		return lots
	for slot in range(2):
		var offset := 8.5+float(slot)*15.0
		var slot_x := float(cell.x)*32.0+offset
		var variant := posmod(hash([seed_value,cell.x,slot]),2)
		for side in [1.0,-1.0]:
			# The smallest module is the fallback where meander narrows a lot.
			var id := slot*2+(1 if side>0 else 0)
			var before := lots.size()
			add_lot(lots,cell,id,"house",variant,slot_x,side,2.3)
			if variant!=0 and lots.size()==before:
				add_lot(lots,cell,id,"house",0,slot_x,side,2.3)
	return lots

func add_lot(lots: Array[Dictionary],cell: Vector2i,slot: int,kind: String,variant: int,along: float,side: float,setback: float) -> void:
	var size: Vector3 = SPEC.dimensions(kind,variant)
	var tangent := Vector2(2.0,roads.centerline(1,0,along+1.0)-roads.centerline(1,0,along-1.0)).normalized()
	var outward := Vector2(-tangent.y,tangent.x)*side
	var facing := -outward
	var yaw := atan2(facing.x,facing.y)
	var reach := Roads.HALF_WIDTH+Roads.SHOULDER+setback+size.z*0.5
	var at := Vector2(along,roads.centerline(1,0,along))+outward*reach
	var extent: Vector2 = SPEC.footprint(kind,variant,yaw)
	var tile := Rect2(Vector2(cell)*Grid.CHUNK_SIZE,Vector2.ONE*Grid.CHUNK_SIZE)
	var rect := Rect2(at-extent*0.5,extent)
	if not tile.grow(-0.25).encloses(rect): return
	for earlier in lots:
		var earlier_size: Vector2 = earlier.footprint
		if rect.grow(1.2).intersects(Rect2(earlier.position-earlier_size*0.5,earlier_size)): return
	var low := INF
	var high := -INF
	for x in [-0.5,0.0,0.5]:
		for z in [-0.5,0.0,0.5]:
			var p := at+tangent*(float(x)*size.x)+outward*(float(z)*size.z)
			if roads.distance_at(p.x,p.y)<Roads.HALF_WIDTH+Roads.SHOULDER+1.1: return
			var y := field.height_at(p.x,p.y)
			low = minf(low,y)
			high = maxf(high,y)
	var back := at+outward*(size.z*0.5+1.5)
	var place_yard := kind=="house" and tile.grow(-0.5).has_point(back)
	lots.append({"id":"building:%d:%d:%d" % [cell.x,cell.y,slot],"cell":cell,"slot":slot,
		"position":at,"kind":kind,"footprint":extent,"height":size.y,
		"floor_y":high+0.06,"foundation_y":low-0.24,"facing":facing,"yaw":yaw,
		"variant":variant,"scale_v3":true,"door_depth":size.z*0.5,"settlement_id":SITE_ID,
		"loot_level":3,"zone_id":"pueblo","settlement_priority":3,"faction_presence":true,
		"yard":back if place_yard else Vector2.INF,
		"two_storey_authored":seed_value==194 and cell==Vector2i(-2,0) and slot==0 and kind=="house"})

func public_space(cell: Vector2i) -> Dictionary:
	if cell!=PARK_CELL: return {}
	return {"id":"plaza-las-palmas","position":Vector2(48,-12),"width":22.0,"depth":15.0}
