extends RefCounted
## C7.4a: additive road-front parcels, independent of streaming cells.
## Nominal block boundaries are existing continuous road axes, not chunks.
## Preserve all approved C7.3 buildings. Each candidate is independently
## deterministic and disjoint from every other candidate in this revision.
const Roads=preload("res://scripts/open_world/generation/road_network.gd")
const Grid=preload("res://scripts/open_world/core/chunk_coordinates.gd")
const Pilot=preload("res://scripts/open_world/generation/pilot_town.gd")
const Campus=preload("res://scripts/open_world/generation/campus_layout.gd")
const Parcels=preload("res://scripts/open_world/generation/variable_parcels.gd")
const MAX_BUILDINGS:int=8
const STREET_WIDTH:float=3.0
const BLOCK_SIZE:float=Roads.INTERVAL

static func block_at(p:Vector2)->Vector2i:
	return Vector2i(((p-Vector2.ONE*Roads.OFFSET)/BLOCK_SIZE).floor())

static func block_bounds(block:Vector2i)->Rect2:
	return Rect2(Vector2(block)*BLOCK_SIZE+Vector2.ONE*Roads.OFFSET,Vector2.ONE*BLOCK_SIZE)

static func cells_for(rect:Rect2)->Array[Vector2i]:
	var lo:Vector2i=Grid.cell_at(rect.position)
	var hi:Vector2i=Grid.cell_at(rect.end-Vector2.ONE*0.0001)
	var cells:Array[Vector2i]=[]
	for x in range(lo.x,hi.x+1):
		for z in range(lo.y,hi.y+1):cells.append(Vector2i(x,z))
	return cells

static func drafts(layout,block:Vector2i)->Array[Dictionary]:
	var result:Array[Dictionary]=[]
	# Sparse initial rollout in actual urban/commercial districts; no change
	# to rural density, the pilot town, or existing road centerlines.
	var macro:Vector2i=block
	if posmod(macro.x+2*macro.y,3)!=0:return result
	var bounds:Rect2=block_bounds(block)
	var zone=layout.profile.zone_at(bounds.get_center())
	if zone.id not in ["pueblo","barrio","clinica","colmados","puerto"]:return result
	var edge:int=posmod(macro.x+macro.y,4)
	var axis:int=0 if edge<2 else 1
	var upper:bool=edge%2==1
	var corridor:int=(block.x if axis==0 else block.y)+(1 if upper else 0)
	var sign_value:float=-1.0 if upper else 1.0
	var inward:=Vector2(sign_value,0) if axis==0 else Vector2(0,sign_value)
	var front:Vector2=-inward
	var side:=Vector2(-front.y,front.x)
	for slot in range(2):
		# 32 m separation along the ROAD, not a cell-relative plot grid.
		# A 12 m maximum frontage means adjacent slots cannot overlap.
		var along:float=(bounds.position.y if axis==0 else bounds.position.x)+48.0+32.0*slot
		var road:float=layout.roads.centerline(axis,corridor,along)
		var road_point:=Vector2(road,along) if axis==0 else Vector2(along,road)
		var width:float=8.0 if slot==0 else 10.0
		var depth:float=10.0 if slot==0 else 12.0
		var kind:String="house"
		if "house" not in zone.allowed or (slot==1 and "shop" in zone.allowed):kind="shop"
		if kind not in zone.allowed:continue
		var footprint:Vector2=side.abs()*width+front.abs()*depth
		var p:Vector2=road_point+inward*(12.0+depth*0.5)
		var local_zone=layout.profile.zone_at(p)
		if kind not in local_zone.allowed:continue
		var rect:=Rect2(p-footprint*0.5,footprint)
		var parcel:Rect2=rect.grow(1.0)
		var door:Vector2=p+front*depth*0.5
		var curb:Vector2=road_point+inward*4.0
		var access_center:Vector2=(door+curb)*0.5
		var access_size:Vector2=(door-curb).abs()+side.abs()*STREET_WIDTH
		var access:=Rect2(access_center-access_size*0.5,access_size)
		var distances:Vector2=layout.roads.distances_at(p.x,p.y)
		var half:Vector2=parcel.size*0.5
		if distances.x<=Roads.HALF_WIDTH+Roads.SHOULDER+half.x+half.y*0.058+0.2 or distances.y<=Roads.HALF_WIDTH+Roads.SHOULDER+half.y+half.x*0.058+0.2:continue
		var occupied:Array[Vector2i]=cells_for(rect)
		if occupied.size()<2:continue
		var members:Array[Vector2i]=cells_for(parcel.merge(access).grow(0.5))
		var permitted:bool=true
		for member in members:
			if not layout.profile.contains(member) or Pilot.AREA.has_point(member):permitted=false;break
		if not permitted:continue
		var low:float=INF
		var high:float=-INF
		for x in range(5):
			for z in range(5):
				var at:Vector2=rect.position+rect.size*Vector2(x/4.0,z/4.0)
				var y:float=layout.heights.height_at(at.x,at.y)
				low=minf(low,y)
				high=maxf(high,y)
		if high-low>0.85:continue
		# The actual route must remain a walkable slope, not just clear in XZ.
		var slope_ok:bool=true
		var previous:float=layout.heights.height_at(door.x,door.y)
		for i in range(1,17):
			var at:Vector2=door.lerp(curb,float(i)/16.0)
			var y:float=layout.heights.height_at(at.x,at.y)
			if absf(y-previous)>door.distance_to(curb)/16.0*0.40:slope_ok=false;break
			previous=y
		if not slope_ok:continue
		var owner:Vector2i=Grid.cell_at(p)
		# Slots 30/31 are reserved exclusively for this block-frontage pass.
		var id:String="building:%d:%d:%d" % [owner.x,owner.y,30+slot]
		result.append({"id":id,"cell":owner,"kind":kind,"position":p,"footprint":footprint,
			"height":3.2 if kind=="house" else 3.8,"floor_y":high+0.10,"foundation_y":low-0.45,
			"facing":front,"variant":posmod(hash([layout.world_seed,block,slot]),3),
			"loot_level":local_zone.loot,"zone_id":local_zone.id,"settlement_priority":local_zone.settlement_priority,
			"faction_presence":local_zone.factions,"architecture_revision":19,
			"parcel_rect":parcel,"parcel_access":[access],"parcel_revision":3,
			"shared_cells":members,"occupied_cells":occupied,"urban_block":block,
			"urban_access":access,"urban_door":door,"urban_curb":curb,"urban_axis":axis,
			"urban_corridor":corridor,"urban_slot":slot})
	return result

static func accepts(layout,lot:Dictionary)->bool:
	var parcel:Rect2=lot.parcel_rect
	var access:Rect2=lot.urban_access
	for member in lot.shared_cells:
		# No recursion: this is the exact previously approved C7.3 layout.
		var prior:Array[Dictionary]=layout.describe_approved(member)
		if prior.size()>=MAX_BUILDINGS:return false
		for old in prior:
			if old.id==lot.id:return false
			if Campus.conflicts_parts(old,parcel,[access]):return false
			if Campus.path_intersects(old,parcel,0.5) or Campus.path_intersects(old,access,0.5):return false
			var reserved:Rect2=Parcels.reserve_rect(old)
			if reserved.grow(0.5).intersects(parcel) or reserved.grow(0.5).intersects(access):return false
	return true

static func for_cell(layout,cell:Vector2i)->Array[Dictionary]:
	var result:Array[Dictionary]=[]
	if layout.profile==null or not layout.profile.contains(cell) or Pilot.AREA.has_point(cell):return result
	var origin:Vector2=Vector2(cell)*Grid.CHUNK_SIZE
	var lo:Vector2i=block_at(origin-Vector2.ONE*1.0)
	var hi:Vector2i=block_at(origin+Vector2.ONE*(Grid.CHUNK_SIZE+1.0))
	for x in range(lo.x,hi.x+1):
		for z in range(lo.y,hi.y+1):
			for lot in drafts(layout,Vector2i(x,z)):
				if cell in lot.shared_cells and accepts(layout,lot):result.append(lot)
	return result
