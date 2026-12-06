extends RefCounted
## Deterministic disjoint 2x2 reservation blocks. No global mutable cache,
## no recursion into final layout, no dependence on load order.
const Grid=preload("res://scripts/open_world/core/chunk_coordinates.gd")
const Roads=preload("res://scripts/open_world/generation/road_network.gd")
const Campus=preload("res://scripts/open_world/generation/campus_layout.gd")
const Pilot=preload("res://scripts/open_world/generation/pilot_town.gd")
const Catalog=preload("res://scripts/open_world/generation/external_building_catalog.gd")
const Parcels=preload("res://scripts/open_world/generation/variable_parcels.gd")
const TYPES=["vinish_hospital","vinish_fuel"]

static func for_cell(layout,cell:Vector2i)->Dictionary:
	var local:=Vector2i(posmod(cell.x,4),posmod(cell.y,4))
	if local.x not in [1,2] or local.y not in [1,2]:return {}
	var anchor:Vector2i=cell-local+Vector2i.ONE
	var chosen:Dictionary=plan(layout,anchor)
	if not chosen.is_empty() and cell in chosen.shared_cells:return chosen
	return {}

static func plan(layout,anchor:Vector2i)->Dictionary:
	if layout.profile==null:return {}
	# Use blocks already excluded by C5's original sparsity hash, preserving
	# every one of the 39 existing campuses without another campus search.
	if posmod(hash([layout.world_seed,anchor,0xc501]),3)!=0:return {}
	# Hash parity on odd-coordinate anchors is not a reliable type split.
	# Alternate macro-grid coordinates; try the other type if no site fits.
	var macro:Vector2i=Vector2i(Vector2(anchor-Vector2i.ONE)/4.0)
	var id:String=TYPES[posmod(macro.x+macro.y,2)]
	var chosen:Dictionary=plan_type(layout,anchor,id)
	if chosen.is_empty():chosen=plan_type(layout,anchor,TYPES[1-posmod(macro.x+macro.y,2)])
	return chosen

static func plan_type(layout,anchor:Vector2i,id:String)->Dictionary:
	var origin:Vector2=Vector2(anchor)*32.0
	var center:Vector2=origin+Vector2.ONE*32.0
	for dx in range(2):
		for dz in range(2):
			var member:Vector2i=anchor+Vector2i(dx,dz)
			if not layout.profile.contains(member) or Pilot.AREA.has_point(member):return {}
	var item:Dictionary=Catalog.ITEMS[id]
	var fuel:bool=id=="vinish_fuel"
	var size:Vector3=item.size
	var block:=Rect2(origin+Vector2.ONE*0.75,Vector2.ONE*62.5)
	var best:Dictionary={}
	var best_score:float=INF
	# Cross an internal seam, not a road or world boundary. Offset search
	# gives flat forecourts a chance without shrinking the source model.
	for axis in range(2):
		for shift in [-5.0,-3.0,0.0,3.0,5.0]:
			for along in [10.0,13.0,16.0,19.0,22.0,25.0,28.0,32.0,36.0,40.0,43.0,46.0,49.0,52.0,55.0]:
				var p:Vector2=Vector2(center.x+float(shift),origin.y+float(along)) if axis==0 else Vector2(origin.x+float(along),center.y+float(shift))
				var zone=layout.profile.zone_at(p)
				if "shop" not in zone.allowed:continue
				var distances:Vector2=layout.roads.distances_at(p.x,p.y)
				if minf(distances.x,distances.y)>38.0:continue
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
				# Reserve the entire fill apron across all participating cells,
				# not merely the model AABB. No road or other lot can intersect it.
				var parcel:Rect2=rect.grow(3.8 if fuel else Parcels.SIDE_BUFFER)
				var approach_size:Vector2=front.abs()*Parcels.ACCESS_DEPTH+side.abs()*Parcels.ACCESS_WIDTH
				var entry:Vector2=p+front*(footprint.dot(front.abs())*0.5+Parcels.ACCESS_DEPTH*0.5)
				var access:=Rect2(entry-approach_size*0.5,approach_size)
				if not block.encloses(parcel) or not block.encloses(access):continue
				var half:Vector2=parcel.size*0.5
				if distances.x<=Roads.HALF_WIDTH+Roads.SHOULDER+half.x+half.y*0.058+0.2 or distances.y<=Roads.HALF_WIDTH+Roads.SHOULDER+half.y+half.x*0.058+0.2:continue
				var clear:bool=true
				for at in [access.position,access.end,Vector2(access.position.x,access.end.y),Vector2(access.end.x,access.position.y),access.get_center()]:
					if layout.roads.reserved(at.x,at.y,0.35):clear=false;break
				if not clear:continue
				var occupied:Array[Vector2i]=cells_for(rect,anchor)
				if occupied.size()<2:continue
				var members:Array[Vector2i]=cells_for(parcel.merge(access).grow(0.5),anchor)
				for member in members:
					var member_zone=layout.profile.zone_at((Vector2(member)+Vector2.ONE*0.5)*32.0)
					if "shop" not in member_zone.allowed:clear=false;break
				if not clear:continue
				var low:float=INF
				var high:float=-INF
				for x in range(7):
					for z in range(7):
						var at:Vector2=rect.position+rect.size*Vector2(x/6.0,z/6.0)
						var y:float=layout.heights.height_at(at.x,at.y)
						low=minf(low,y)
						high=maxf(high,y)
				var relief:float=high-low
				# A fuel parcel can be leveled by bounded fill instead of
				# requiring a naturally flat 16.4 x 12 metre rectangle.
				if relief>1.25:continue
				var score:float=relief+absf(float(shift))*0.012
				if score>=best_score:continue
				best_score=score
				var owner:Vector2i=Grid.cell_at(p)
				var slot:int=10 if fuel else 12
				best={"id":"building:%d:%d:%d" % [owner.x,owner.y,slot],"cell":owner,"kind":"shop","position":p,"footprint":footprint,
					"height":size.y,"floor_y":high+0.02 if fuel else high+0.10,"foundation_y":low-0.45,"facing":front,"variant":0,
					"architecture_revision":18,"external_asset":id,"external_scale":1.0,"loot_level":zone.loot,"zone_id":zone.id,
					"settlement_priority":zone.settlement_priority,"faction_presence":zone.factions,"parcel_rect":parcel,"parcel_access":[access],
					"parcel_revision":2,"shared_cells":members,"occupied_cells":occupied,"shared_anchor":anchor}
				if fuel:best["forecourt_grade"]=true
	return best

static func cells_for(rect:Rect2,anchor:Vector2i)->Array[Vector2i]:
	var cells:Array[Vector2i]=[]
	for x in range(2):
		for z in range(2):
			var cell:Vector2i=anchor+Vector2i(x,z)
			if rect.intersects(Rect2(Vector2(cell)*32.0,Vector2.ONE*32.0)):cells.append(cell)
	return cells
