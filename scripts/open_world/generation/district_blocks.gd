extends RefCounted
## Street-first local districts. The previous layout is a protection source,
## not a source of lot dimensions. No recursion or global mutable state.
const Urban=preload("res://scripts/open_world/generation/urban_blocks.gd")
const Roads=preload("res://scripts/open_world/generation/road_network.gd")
const Grid=preload("res://scripts/open_world/core/chunk_coordinates.gd")
const Pilot=preload("res://scripts/open_world/generation/pilot_town.gd")
const Campus=preload("res://scripts/open_world/generation/campus_layout.gd")
const Parcels=preload("res://scripts/open_world/generation/variable_parcels.gd")
const WIDTH:float=5.0
const LENGTH:float=54.0
static func rect_between(a:Vector2,b:Vector2,axis:Vector2,width:float)->Rect2:
	var transverse:Vector2=Vector2(-axis.y,axis.x).abs()*width
	return Rect2(a.min(b)-transverse*0.5,(a-b).abs()+transverse)
static func protected(lot:Dictionary)->bool:
	return lot.has("external_asset") or lot.has("shared_cells") or lot.has("campus_id") or lot.get("scale_v3",false)
static func conflicts(old:Dictionary,rect:Rect2,paths:Array=[])->bool:
	if Campus.conflicts_parts(old,rect,paths) or Campus.path_intersects(old,rect,0.5):return true
	var prior:Rect2=Parcels.reserve_rect(old)
	if prior.grow(0.5).intersects(rect):return true
	for path in paths:
		if prior.grow(0.5).intersects(path) or Campus.path_intersects(old,path,0.5):return true
	return false
static func affected(old:Dictionary,plan_data:Dictionary)->bool:
	if conflicts(old,plan_data.street.rect):return true
	for lot in plan_data.lots:
		if conflicts(old,lot.parcel_rect,lot.parcel_access):return true
	return false
static func eligible(layout,block:Vector2i)->bool:
	if layout.profile==null or posmod(block.x+2*block.y,3)!=1:return false
	var zone=layout.profile.zone_at(Urban.block_bounds(block).get_center())
	return zone.id in ["pueblo","barrio","clinica","colmados","puerto"]
static func street_draft(layout,block:Vector2i)->Dictionary:
	var bounds:Rect2=Urban.block_bounds(block)
	var edge:int=posmod(block.x-block.y,4)
	var axis:int=0 if edge<2 else 1
	var upper:bool=edge%2==1
	var corridor:int=(block.x if axis==0 else block.y)+(1 if upper else 0)
	var inward:=Vector2(-1 if upper else 1,0) if axis==0 else Vector2(0,-1 if upper else 1)
	var along:float=(bounds.position.y if axis==0 else bounds.position.x)+64.0
	var cross:float=layout.roads.centerline(axis,corridor,along)
	var junction:=Vector2(cross,along) if axis==0 else Vector2(along,cross)
	var start:Vector2=junction+inward*3.0
	var end:Vector2=junction+inward*LENGTH
	return {"id":"street:%d:%d" % [block.x,block.y],"block":block,"rect":rect_between(start,end,inward,WIDTH),"start":start,"end":end,"inward":inward,"junction":junction,"width":WIDTH}
static func slope_ok(layout,a:Vector2,b:Vector2)->bool:
	var count:int=maxi(1,ceili(a.distance_to(b)))
	var previous:float=layout.heights.height_at(a.x,a.y)
	for i in range(1,count+1):
		var at:Vector2=a.lerp(b,float(i)/count)
		var y:float=layout.heights.height_at(at.x,at.y)
		if absf(y-previous)>a.distance_to(b)/count*0.40:return false
		previous=y
	return true
static func plan(layout,block:Vector2i)->Dictionary:
	if not eligible(layout,block):return {}
	var street:Dictionary=street_draft(layout,block)
	var axis:Vector2=street.inward
	var side:=Vector2(-axis.y,axis.x)
	var junction:Vector2=street.junction
	var rect:Rect2=street.rect
	for offset in [-2.0,0.0,2.0]:
		if not slope_ok(layout,street.start+side*float(offset),street.end+side*float(offset)):return {}
	var records:Dictionary={}
	for member in Urban.cells_for(rect.grow(0.75)):
		if not layout.profile.contains(member) or Pilot.AREA.has_point(member):return {}
		var prior:Array[Dictionary]=layout.describe_frontage(member)
		records[member]=prior
		for old in prior:
			if old.has("shared_cells") or old.has("campus_id"):return {}
			if protected(old) and conflicts(old,rect):return {}
	var zone=layout.profile.zone_at(Urban.block_bounds(block).get_center())
	var lots:Array[Dictionary]=[]
	var slots:int=2 if zone.id=="pueblo" else 3
	for row in range(2):
		var outward:Vector2=side*(-1.0 if row==0 else 1.0)
		var front:Vector2=-outward
		for slot in range(slots):
			var longitudinal:float=16.0+16.0*slot
			var width:float=8.0 if slot%2==0 else 10.0
			var depth:float=10.0 if slot%2==0 else 12.0
			var kind:String="house"
			if "house" not in zone.allowed or (zone.id in ["colmados","puerto"] and slot==0):kind="shop"
			if kind not in zone.allowed:continue
			var centerline:Vector2=junction+axis*longitudinal
			var door:Vector2=centerline+outward*4.5
			var center:Vector2=door+outward*depth*0.5
			var curb:Vector2=centerline+outward*WIDTH*0.5
			var footprint:Vector2=axis.abs()*width+side.abs()*depth
			var shell:=Rect2(center-footprint*0.5,footprint)
			var parcel:Rect2=shell.grow(1.0)
			var access:Rect2=rect_between(door,curb,front,2.4)
			var local_zone=layout.profile.zone_at(center)
			if kind not in local_zone.allowed:continue
			var distances:Vector2=layout.roads.distances_at(center.x,center.y)
			var half:Vector2=parcel.size*0.5
			if distances.x<=Roads.HALF_WIDTH+Roads.SHOULDER+half.x+half.y*0.058+0.2 or distances.y<=Roads.HALF_WIDTH+Roads.SHOULDER+half.y+half.x*0.058+0.2:continue
			var members:Array[Vector2i]=Urban.cells_for(parcel.merge(access).grow(0.75))
			var valid:bool=true
			for member in members:
				if not layout.profile.contains(member) or Pilot.AREA.has_point(member):valid=false;break
				if not records.has(member):records[member]=layout.describe_frontage(member)
				for old in records[member]:
					if old.has("shared_cells") or old.has("campus_id") or (protected(old) and conflicts(old,parcel,[access])):valid=false;break
				if not valid:break
			if not valid:continue
			var low:float=INF
			var high:float=-INF
			for x in range(5):
				for z in range(5):
					var at:Vector2=shell.position+shell.size*Vector2(x/4.0,z/4.0)
					var y:float=layout.heights.height_at(at.x,at.y)
					low=minf(low,y)
					high=maxf(high,y)
			if high-low>0.85 or not slope_ok(layout,door,curb):continue
			var owner:Vector2i=Grid.cell_at(center)
			var id:String="building:%d:%d:%d" % [owner.x,owner.y,40+row*3+slot]
			lots.append({"id":id,"cell":owner,"kind":kind,"position":center,"footprint":footprint,
				"height":3.2 if kind=="house" else 3.8,"floor_y":high+0.10,"foundation_y":low-0.45,
				"facing":front,"variant":posmod(hash([layout.world_seed,block,row,slot]),3),
				"loot_level":local_zone.loot,"zone_id":local_zone.id,"settlement_priority":local_zone.settlement_priority,
				"faction_presence":local_zone.factions,"architecture_revision":20,"parcel_rect":parcel,"parcel_access":[access],
				"parcel_revision":4,"shared_cells":members,"occupied_cells":Urban.cells_for(shell),"urban_block":block,
				"district_id":street.id,"urban_access":access,"urban_door":door,"urban_curb":curb})
	if lots.size()<3:return {}
	var result:Dictionary={"street":street,"lots":lots}
	var cells:Array[Vector2i]=Urban.cells_for(rect.grow(0.75))
	for lot in lots:
		for member in lot.shared_cells:
			if member not in cells:cells.append(member)
	result["cells"]=cells
	for member in cells:
		var count:int=0
		for old in records[member]:
			if affected(old,result):
				if protected(old):return {}
			else:count+=1
		for lot in lots:
			if member in lot.shared_cells:count+=1
		if count>8:return {}
	return result
static func for_cell(layout,cell:Vector2i,cache:Dictionary)->Dictionary:
	if layout.profile==null or not layout.profile.contains(cell) or Pilot.AREA.has_point(cell):return {}
	var origin:Vector2=Vector2(cell)*Grid.CHUNK_SIZE
	var lo:Vector2i=Urban.block_at(origin-Vector2.ONE)
	var hi:Vector2i=Urban.block_at(origin+Vector2.ONE*(Grid.CHUNK_SIZE+1.0))
	var tile:=Rect2(origin,Vector2.ONE*Grid.CHUNK_SIZE)
	for x in range(lo.x,hi.x+1):
		for z in range(lo.y,hi.y+1):
			var block:=Vector2i(x,z)
			if not eligible(layout,block):continue
			var street:Dictionary=street_draft(layout,block)
			var axis:Vector2=street.inward.abs()
			var transverse:Vector2=Vector2(axis.y,axis.x)
			var margin:Vector2=transverse*18.0+axis*3.0
			var span:Rect2=Rect2(street.rect.position-margin,street.rect.size+margin*2.0)
			if not span.intersects(tile):continue
			if not cache.has(block):cache[block]=plan(layout,block)
			var result:Dictionary=cache[block]
			if not result.is_empty() and cell in result.cells:return result
	return {}
static func apply(cell:Vector2i,prior:Array[Dictionary],plan_data:Dictionary)->Array[Dictionary]:
	if plan_data.is_empty():return prior
	var result:Array[Dictionary]=[]
	for old in prior:
		if not affected(old,plan_data):result.append(old)
	for lot in plan_data.lots:
		if cell in lot.shared_cells:result.append(lot)
	return result
static func streets_for(cell:Vector2i,plan_data:Dictionary)->Array[Dictionary]:
	var result:Array[Dictionary]=[]
	if not plan_data.is_empty() and cell in Urban.cells_for(plan_data.street.rect.grow(0.75)):result.append(plan_data.street)
	return result
static func environment(buildings:Array,streets:Array)->Array:
	var result:Array=buildings.duplicate()
	for street in streets:
		var rect:Rect2=street.rect
		result.append({"id":street.id,"kind":"street_mask","position":rect.get_center(),"footprint":Vector2.ZERO,"facing":Vector2.ZERO,"parcel_access":[rect]})
	return result
