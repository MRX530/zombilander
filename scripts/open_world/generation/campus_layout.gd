extends RefCounted
## Two independently streamed full-scale wings in a disjoint 2x2 planning block.
const Grid=preload("res://scripts/open_world/core/chunk_coordinates.gd")
const Catalog=preload("res://scripts/open_world/generation/external_building_catalog.gd")
const Pilot=preload("res://scripts/open_world/generation/pilot_town.gd")
const Roads=preload("res://scripts/open_world/generation/road_network.gd")
const TYPES=["vinish_hospital","vinish_school","vinish_factory","vinish_warehouse","vinish_apartments"]
const SLOT:int=21
const PATH_WIDTH:float=2.4

static func module_for(layout,cell:Vector2i,base:Array[Dictionary])->Dictionary:
	var local:=Vector2i(posmod(cell.x,4),posmod(cell.y,4))
	if local.x not in [1,2] or local.y not in [1,2]:return {}
	var anchor:Vector2i=cell-local+Vector2i.ONE
	if posmod(hash([layout.world_seed,anchor,0xc501]),3)==0:return {}
	var records:Dictionary={}
	records[cell]=base
	var chosen:Array[Dictionary]=plan(layout,anchor,records)
	for wing in chosen:
		if wing.cell==cell:return wing
	return {}

## Preserve every previously valid C5-R1 campus. If the legacy free-space
## search fails, reserve the campus footprint before allocating conflicting
## generic parcels. External C1-C4 lots are never displaced.
static func plan(layout,anchor:Vector2i,records:Dictionary={})->Array[Dictionary]:
	var chosen:Array[Dictionary]=search(layout,anchor,records,false)
	if chosen.is_empty():chosen=search(layout,anchor,records,true)
	# Thin residential complexes AFTER choosing a site. Never change the
	# geometry, identity or position of a retained campus, or replace an
	# institutional campus. Rejected residential blocks restore base lots.
	if not chosen.is_empty() and chosen[0].external_asset=="vinish_apartments":
		if posmod(hash([layout.world_seed,anchor,0xc505]),5)!=0:
			var empty:Array[Dictionary]=[]
			return empty
	return chosen

static func search(layout,anchor:Vector2i,records:Dictionary,reserve_first:bool)->Array[Dictionary]:
	var empty:Array[Dictionary]=[]
	if layout.profile==null:return empty
	for dx in range(2):
		for dz in range(2):
			var cell:=anchor+Vector2i(dx,dz)
			if not layout.profile.contains(cell) or Pilot.AREA.has_point(cell):return empty
	var offset:int=posmod(hash([layout.world_seed,anchor,0xc502]),TYPES.size())
	var order:int=posmod(hash([layout.world_seed,anchor,0xc503]),4)
	for index in range(TYPES.size()):
		var asset:String=TYPES[(offset+index)%TYPES.size()]
		var item:Dictionary=Catalog.ITEMS[asset]
		var zone=layout.profile.zone_at(Vector2(anchor+Vector2i.ONE)*Grid.CHUNK_SIZE)
		if str(item.kind) not in zone.allowed:continue
		for i in range(4):
			var pair:int=(i+order)%4
			var along:=Vector2i.RIGHT if pair<2 else Vector2i.DOWN
			var first:=anchor+(Vector2i(0,pair) if pair<2 else Vector2i(pair-2,0))
			var front:=Vector2(0,-1 if pair==0 else 1) if pair<2 else Vector2(-1 if pair==2 else 1,0)
			var cells:Array[Vector2i]=[first,first+along]
			var lots:Array[Dictionary]=[]
			for member in cells:
				if not records.has(member):records[member]=layout.describe_base(member)
			for shift in [0.0,2.0,-2.0,4.0,-4.0]:
				lots.clear()
				for wing in range(2):
					var member:Vector2i=cells[wing]
					var descriptor:Dictionary=make_module(layout,anchor,member,asset,item,front,along,wing,float(shift),records[member],reserve_first)
					if descriptor.is_empty():break
					lots.append(descriptor)
				if lots.size()!=2:continue
				var a:=Rect2(lots[0].position-lots[0].footprint*0.5,lots[0].footprint)
				var b:=Rect2(lots[1].position-lots[1].footprint*0.5,lots[1].footprint)
				var extent:Rect2=a.merge(b)
				for lot in lots:
					lot["campus_bounds"]=extent
					lot["campus_cells"]=cells.duplicate()
				return lots
		# On the reservation pass try other permitted types if the preferred
		# one cannot satisfy the geometry. R1 keeps its original selection.
		if not reserve_first:return empty
	return empty

static func make_module(layout,anchor:Vector2i,cell:Vector2i,asset:String,item:Dictionary,front:Vector2,along:Vector2i,wing:int,shift:float,base:Array,reserve_first:bool=false)->Dictionary:
	if not reserve_first and base.size()>=8:return {}
	var origin:=Vector2(cell)*Grid.CHUNK_SIZE
	var size:Vector3=item.size
	var footprint:=Vector2(size.z,size.x) if absf(front.x)>0.5 else Vector2(size.x,size.z)
	var p:Vector2=origin+Vector2.ONE*16.0+front*shift
	var zone=layout.profile.zone_at(p)
	if str(item.kind) not in zone.allowed:return {}
	var rect:=Rect2(p-footprint*0.5,footprint)
	if not Rect2(origin+Vector2.ONE*0.75,Vector2.ONE*30.5).encloses(rect):return {}
	var distances:Vector2=layout.roads.distances_at(p.x,p.y)
	var half:Vector2=footprint*0.5
	if distances.x<=Roads.HALF_WIDTH+Roads.SHOULDER+half.x+half.y*0.058+1.0 or distances.y<=Roads.HALF_WIDTH+Roads.SHOULDER+half.y+half.x*0.058+1.0:return {}
	var axis:=Vector2(along)
	var depth:float=footprint.dot(front.abs())*0.5
	var door:Vector2=p+front*depth
	var hub:Vector2=door+front*2.7
	var seam:Vector2=hub+axis*(16.0 if wing==0 else -16.0)
	var walkway:=Rect2(hub.min(seam)-front.abs()*PATH_WIDTH*0.5,(hub-seam).abs()+front.abs()*PATH_WIDTH)
	var approach:=Rect2(door.min(hub)-axis.abs()*PATH_WIDTH*0.5,(door-hub).abs()+axis.abs()*PATH_WIDTH)
	var bounds:=Rect2(origin,Vector2.ONE*32.0)
	if not bounds.encloses(walkway) or not bounds.encloses(approach):return {}
	var retained:int=0
	for old in base:
		if conflicts_parts(old,rect,[walkway,approach]):
			if not reserve_first or old.has("external_asset") or old.get("scale_v3",false):return {}
		else:retained+=1
	if retained>=8:return {}
	for path in [walkway,approach]:
		for corner in [path.position,path.end,Vector2(path.position.x,path.end.y),Vector2(path.end.x,path.position.y),path.get_center()]:
			if layout.roads.reserved(corner.x,corner.y,0.35):return {}
	var low:float=INF
	var high:float=-INF
	for x in range(7):
		for z in range(7):
			var at:Vector2=rect.position+rect.size*Vector2(x/6.0,z/6.0)
			var y:float=layout.heights.height_at(at.x,at.y)
			low=minf(low,y)
			high=maxf(high,y)
	if high-low>(1.8 if reserve_first else 1.5):return {}
	return {"id":"building:%d:%d:%d" % [cell.x,cell.y,SLOT],"cell":cell,"kind":item.kind,"position":p,"footprint":footprint,"floor_y":high+0.10,"foundation_y":low-0.45,"height":size.y,"facing":front,"variant":0,"architecture_revision":16,"external_asset":asset,"external_scale":1.0,"campus_id":"campus:%d:%d:%s" % [anchor.x,anchor.y,asset],"campus_wing":wing,"campus_anchor":anchor,"campus_reserved_first":reserve_first,"campus_paths":[walkway,approach],"campus_hub":hub,"campus_seam":seam,"loot_level":zone.loot,"zone_id":zone.id,"settlement_priority":zone.settlement_priority,"faction_presence":zone.factions}

## Shared reservation predicate: planning and final placement must agree.
## Preserve all non-conflicting lots, including approach space and courts.
static func conflicts_parts(old:Dictionary,rect:Rect2,paths:Array)->bool:
	var old_rect:=Rect2(old.position-old.footprint*0.5,old.footprint)
	var old_front:Vector2=old.facing
	var old_depth:float=old.footprint.dot(old_front.abs())*0.5
	var old_entry:Vector2=old.position+old_front*(old_depth+1.6)
	var entry_size:Vector2=old_front.abs()*3.2+Vector2(-old_front.y,old_front.x).abs()*2.6
	var reserved:=Rect2(old_entry-entry_size*0.5,entry_size)
	var pieces:Array[Rect2]=[rect.grow(0.75)]
	for path in paths:pieces.append(path.grow(0.5))
	for piece in pieces:
		if piece.intersects(old_rect) or piece.intersects(reserved):return true
		if old.has("court_rect") and piece.intersects(old.court_rect):return true
	return false

static func conflicts(old:Dictionary,wing:Dictionary)->bool:
	var rect:=Rect2(wing.position-wing.footprint*0.5,wing.footprint)
	return conflicts_parts(old,rect,wing.campus_paths)

static func reserve(base:Array[Dictionary],wing:Dictionary)->Array[Dictionary]:
	var result:Array[Dictionary]=[]
	for lot in base:
		if not wing.get("campus_reserved_first",false) or not conflicts(lot,wing):
			result.append(lot)
		elif lot.has("external_asset") or lot.get("scale_v3",false):
			# Fail closed if a future planner violates the protected-lot contract.
			push_error("Campus reservation intersects protected building "+str(lot.id))
			return base
	result.append(wing)
	return result

static func path_contains(building:Dictionary,p:Vector2,margin:float=0.0)->bool:
	for path in building.get("campus_paths",[])+building.get("parcel_access",[]):
		if path.grow(margin).has_point(p):return true
	return false

static func path_intersects(building:Dictionary,rect:Rect2,margin:float=0.0)->bool:
	for path in building.get("campus_paths",[])+building.get("parcel_access",[]):
		if path.grow(margin).intersects(rect):return true
	return false
