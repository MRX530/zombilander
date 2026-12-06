extends RefCounted
## C7.2b: explicit property boundaries for the final, already approved layout.
## Never change building dimensions, placement, identity or shared ownership.
const Grid=preload("res://scripts/open_world/core/chunk_coordinates.gd")
const Roads=preload("res://scripts/open_world/generation/road_network.gd")

static func shell(lot:Dictionary)->Rect2:
	return Rect2(lot.position-lot.footprint*0.5,lot.footprint)

static func fixed_parts(lot:Dictionary)->Array[Rect2]:
	var parts:Array[Rect2]=[lot.get("parcel_rect",shell(lot))]
	for path in lot.get("parcel_access",[])+lot.get("campus_paths",[]):parts.append(path)
	if lot.has("court_rect"):parts.append(lot.court_rect)
	return parts

static func road_clear(rect:Rect2,roads)->bool:
	var center:Vector2=rect.get_center()
	var d:Vector2=roads.distances_at(center.x,center.y)
	var h:Vector2=rect.size*0.5
	var clearance:float=Roads.HALF_WIDTH+Roads.SHOULDER
	return d.x>clearance+h.x+h.y*0.058 and d.y>clearance+h.y+h.x*0.058

static func available(rect:Rect2,id:String,tile:Rect2,roads,claims:Dictionary,streets:Array)->bool:
	if not tile.encloses(rect) or not road_clear(rect,roads):return false
	for other in claims:
		if other==id:continue
		for part in claims[other]:
			if rect.intersects(part):return false
	for street in streets:
		if rect.intersects(street.rect):return false
	return true

static func entry(lot:Dictionary,length:float,width:float=1.8)->Rect2:
	var front:Vector2=lot.facing.normalized()
	var side:=Vector2(-front.y,front.x)
	var depth:float=float(lot.get("door_depth",lot.footprint.x*0.5 if absf(front.x)>0.5 else lot.footprint.y*0.5))
	var size:Vector2=front.abs()*length+side.abs()*width
	var center:Vector2=lot.position+front*(depth+length*0.5)
	return Rect2(center-size*0.5,size)

# A pedestrian approach may meet the public shoulder, but never the asphalt.
static func pedestrian_clear(rect:Rect2,id:String,tile:Rect2,roads,claims:Dictionary,streets:Array)->bool:
	if not tile.encloses(rect):return false
	var p:Vector2=rect.get_center()
	var d:Vector2=roads.distances_at(p.x,p.y)
	var h:Vector2=rect.size*0.5
	if d.x<Roads.HALF_WIDTH+h.x+h.y*0.058 or d.y<Roads.HALF_WIDTH+h.y+h.x*0.058:return false
	for other in claims:
		if other==id:continue
		for part in claims[other]:
			if rect.intersects(part):return false
	for street in streets:
		if rect.intersects(street.rect):return false
	return true

static func plan(cell:Vector2i,lots:Array,streets:Array,roads,neighbor_lots:Array=[],neighbor_streets:Array=[])->Dictionary:
	var tile:=Rect2(Vector2(cell)*Grid.CHUNK_SIZE,Vector2.ONE*Grid.CHUNK_SIZE)
	var ordered:Array=lots.duplicate()
	ordered.sort_custom(func(a:Dictionary,b:Dictionary)->bool:return str(a.id)<str(b.id))
	var claims:Dictionary={}
	var result:Dictionary={}
	for lot in ordered:claims[lot.id]=fixed_parts(lot)
	# Fixed imported/district/campus rights are never recalculated.
	for lot in ordered:
		var id:String=lot.id
		if lot.has("parcel_rect") or lot.has("campus_id"):
			result[id]={"id":id,"owner":lot.cell,"rect":lot.get("parcel_rect",shell(lot)),
				"access":lot.get("parcel_access",lot.get("campus_paths",[])).duplicate(),
				"source":"approved","court_reserved":true,"status":"fixed"}
			continue
		var core:Rect2=shell(lot)
		var required:Rect2=core
		if lot.has("court_rect"):required=required.merge(lot.court_rect)
		var chosen:Rect2=core
		var placed:bool=false
		for margin in [1.5,1.0,0.5,0.0]:
			var candidate:Rect2=required.grow(float(margin))
			if available(candidate,id,tile,roads,claims,streets):
				chosen=candidate
				placed=true
				break
		if not placed and required!=core:
			for margin in [1.0,0.5,0.0]:
				var candidate:Rect2=core.grow(float(margin))
				if available(candidate,id,tile,roads,claims,streets):
					chosen=candidate
					placed=true
					break
		var access:Array[Rect2]=[]
		if lot.facing.length_squared()>0.5:
			for length in [2.6,2.0,1.5]:
				var approach:Rect2=entry(lot,float(length))
				if available(approach,id,tile,roads,claims,streets):
					access.append(approach)
					break
		if access.is_empty() and lot.facing.length_squared()>0.5:
			for width in [1.8,1.4,1.2]:
				if not access.is_empty():break
				for length in [2.6,2.0,1.5,1.25,1.0]:
					var approach:Rect2=entry(lot,float(length),float(width))
					if pedestrian_clear(approach,id,tile,roads,claims,streets):
						access.append(approach)
						break
		if access.is_empty() and lot.facing.length_squared()>0.5 and not neighbor_lots.is_empty():
			var extended_claims:Dictionary=claims.duplicate()
			for neighbor in neighbor_lots:
				if not extended_claims.has(neighbor.id):extended_claims[neighbor.id]=fixed_parts(neighbor)
			for width in [1.8,1.4,1.2]:
				if not access.is_empty():break
				for length in [2.6,2.0,1.5,1.25,1.0]:
					var approach:Rect2=entry(lot,float(length),float(width))
					if not tile.encloses(approach) and pedestrian_clear(approach,id,tile.grow(Grid.CHUNK_SIZE),roads,extended_claims,streets+neighbor_streets):
						access.append(approach)
						break
		var court_ok:bool=not lot.has("court_rect") or chosen.encloses(lot.court_rect)
		var status:String="allocated" if placed and court_ok and not access.is_empty() else "needs_review"
		result[id]={"id":id,"owner":lot.cell,"rect":chosen,"access":access,
			"source":"pilot" if lot.get("scale_v3",false) else "procedural",
			"court_reserved":court_ok,"status":status}
		var reserved:Array[Rect2]=fixed_parts(lot)
		reserved.append(chosen)
		reserved.append_array(access)
		claims[id]=reserved
	return result
