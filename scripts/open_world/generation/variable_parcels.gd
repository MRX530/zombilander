extends RefCounted
## C7.2a. Replan imported single-shell proposals at normalized scale.
## The old layout is ONLY a deterministic source of IDs/types and C5
## reservations. Campus geometry stays intact. Normalized buildings reserve
## their complete envelope, side clearance and entrance first; generic lots
## may be omitted only if they conflict. No fallback to underscale assets.
## This increment deliberately fits within a cell; crossing-cell ownership
## and true city blocks are a separate next step.
const Grid=preload("res://scripts/open_world/core/chunk_coordinates.gd")
const Roads=preload("res://scripts/open_world/generation/road_network.gd")
const Campus=preload("res://scripts/open_world/generation/campus_layout.gd")
const Catalog=preload("res://scripts/open_world/generation/external_building_catalog.gd")
const Metrics=preload("res://scripts/open_world/generation/architectural_scale.gd")
const MAX_BUILDINGS:int=8
const SIDE_BUFFER:float=0.85
const ACCESS_DEPTH:float=2.6
const ACCESS_WIDTH:float=2.4

static func size_for(id:String)->Vector3:
	return Vector3(10.06153,6.467843,11.8566) if id=="vinish_boarded_house" else Catalog.ITEMS[id].size

static func envelope(lot:Dictionary)->Rect2:
	return Rect2(lot.position-lot.footprint*0.5,lot.footprint)

static func reserve_rect(lot:Dictionary)->Rect2:
	return lot.get("parcel_rect",envelope(lot))

static func conflicts_generic(old:Dictionary,normalized:Dictionary)->bool:
	return Campus.conflicts_parts(old,reserve_rect(normalized),normalized.get("parcel_access",[]))

static func rebuild(layout,cell:Vector2i,legacy:Array[Dictionary])->Array[Dictionary]:
	var generic:Array[Dictionary]=[]
	var proposals:Array[Dictionary]=[]
	var accepted:Array[Dictionary]=[]
	for old in legacy:
		if old.has("campus_id") or old.has("shared_cells"):accepted.append(old)
		elif old.has("external_asset"):
			if old.external_asset not in ["vinish_hospital","vinish_fuel"]:proposals.append(old)
		else:generic.append(old)
	# Large footprints first; then smaller parcels can use the remainder.
	proposals.sort_custom(func(a:Dictionary,b:Dictionary)->bool:
		var sa:Vector3=size_for(a.external_asset)*Metrics.factor(a.external_asset)
		var sb:Vector3=size_for(b.external_asset)*Metrics.factor(b.external_asset)
		var aa:float=sa.x*sa.z
		var bb:float=sb.x*sb.z
		return str(a.id)<str(b.id) if is_equal_approx(aa,bb) else aa>bb)
	for old in proposals:
		var lot:Dictionary=place(layout,cell,old,accepted)
		if lot.is_empty():continue
		var kept:Array[Dictionary]=[]
		var protected:bool=false
		for prior in generic:
			if conflicts_generic(prior,lot):
				if prior.get("scale_v3",false):protected=true;break
			else:kept.append(prior)
		if protected:continue
		if kept.size()+accepted.size()>=MAX_BUILDINGS:continue
		generic=kept
		accepted.append(lot)
	var result:Array[Dictionary]=generic.duplicate()
	result.append_array(accepted)
	return result

static func place(layout,cell:Vector2i,old:Dictionary,accepted:Array[Dictionary])->Dictionary:
	var origin:=Vector2(cell)*Grid.CHUNK_SIZE
	var candidates:Array[Vector2]=[old.position]
	for x in [8.0,12.0,16.0,20.0,24.0]:
		for z in [8.0,12.0,16.0,20.0,24.0]:
			var p:Vector2=origin+Vector2(x,z)
			if p!=old.position:candidates.append(p)
	var start:Vector2=old.position
	candidates.sort_custom(func(a:Vector2,b:Vector2)->bool:
		var da:float=a.distance_squared_to(start)
		var db:float=b.distance_squared_to(start)
		if is_equal_approx(da,db):return a.x<b.x if a.x!=b.x else a.y<b.y
		return da<db)
	var id:String=old.external_asset
	var factor:float=Metrics.factor(id)
	var size:Vector3=size_for(id)*factor
	for p in candidates:
		var zone=layout.profile.zone_at(p)
		if str(old.kind) not in zone.allowed or layout.roads.distance_at(p.x,p.y)>38.0:continue
		var distances:Vector2=layout.roads.distances_at(p.x,p.y)
		var front:=Vector2.ZERO
		if distances.x<distances.y:
			var corridor:int=roundi((p.x-Roads.OFFSET)/Roads.INTERVAL)
			front.x=signf(layout.roads.centerline(0,corridor,p.y)-p.x)
		else:
			var corridor:int=roundi((p.y-Roads.OFFSET)/Roads.INTERVAL)
			front.y=signf(layout.roads.centerline(1,corridor,p.x)-p.y)
		if front==Vector2.ZERO:continue
		var side:=Vector2(-front.y,front.x)
		var footprint:=Vector2(size.z,size.x) if absf(front.x)>0.5 else Vector2(size.x,size.z)
		var rect:=Rect2(p-footprint*0.5,footprint)
		var parcel:=rect.grow(SIDE_BUFFER)
		var approach_size:Vector2=front.abs()*ACCESS_DEPTH+side.abs()*ACCESS_WIDTH
		var approach_center:Vector2=p+front*(footprint.dot(front.abs())*0.5+ACCESS_DEPTH*0.5)
		var approach:=Rect2(approach_center-approach_size*0.5,approach_size)
		var bounds:=Rect2(origin+Vector2.ONE*0.25,Vector2.ONE*31.5)
		if not bounds.encloses(parcel) or not bounds.encloses(approach):continue
		var half:Vector2=parcel.size*0.5
		if distances.x<=Roads.HALF_WIDTH+Roads.SHOULDER+half.x+half.y*0.058+0.2 or distances.y<=Roads.HALF_WIDTH+Roads.SHOULDER+half.y+half.x*0.058+0.2:continue
		var clear:bool=true
		for at in [approach.position,approach.end,Vector2(approach.position.x,approach.end.y),Vector2(approach.end.x,approach.position.y),approach.get_center()]:
			if layout.roads.reserved(at.x,at.y,0.35):clear=false;break
		if not clear:continue
		for prior in accepted:
			if Campus.conflicts_parts(prior,parcel,[approach]) or Campus.path_intersects(prior,parcel,0.5) or Campus.path_intersects(prior,approach,0.5) or reserve_rect(prior).intersects(parcel) or reserve_rect(prior).intersects(approach) or Campus.path_intersects(prior,parcel,0.5):
				clear=false;break
		if not clear:continue
		var low:float=INF
		var high:float=-INF
		for x in range(7):
			for z in range(7):
				var at:Vector2=rect.position+rect.size*Vector2(x/6.0,z/6.0)
				var y:float=layout.heights.height_at(at.x,at.y)
				low=minf(low,y)
				high=maxf(high,y)
		var fuel:bool=id=="vinish_fuel"
		if high-low>(0.45 if fuel else 1.25):continue
		var lot:Dictionary=old.duplicate(true)
		lot.merge({"position":p,"footprint":footprint,"facing":front,"external_scale":factor,
			"height":size.y,"floor_y":low-0.02 if fuel else high+0.10,"foundation_y":low-0.45,
			"loot_level":zone.loot,"zone_id":zone.id,"settlement_priority":zone.settlement_priority,"faction_presence":zone.factions,
			"parcel_rect":parcel,"parcel_access":[approach],"parcel_revision":1,"architecture_revision":17},true)
		return lot
	return {}
