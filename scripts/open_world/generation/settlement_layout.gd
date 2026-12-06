extends RefCounted
## Stable building descriptors. No nodes, physics or population mutation.
const Profile = preload("res://scripts/open_world/generation/finite_world.gd")
const Pilot = preload("res://scripts/open_world/generation/pilot_town.gd")
var profile: Profile
var pilot: Pilot
const Grid = preload("res://scripts/open_world/core/chunk_coordinates.gd")
const BiomeField = preload("res://scripts/open_world/generation/biome_field.gd")
const RoadNetwork = preload("res://scripts/open_world/generation/road_network.gd")
const HeightField = preload("res://scripts/open_world/terrain/height_field.gd")
const ExternalCatalog = preload("res://scripts/open_world/generation/external_building_catalog.gd")
const Campus = preload("res://scripts/open_world/generation/campus_layout.gd")
const Parcels = preload("res://scripts/open_world/generation/variable_parcels.gd")
const Shared = preload("res://scripts/open_world/generation/shared_parcels.gd")
const Urban = preload("res://scripts/open_world/generation/urban_blocks.gd")
const District = preload("res://scripts/open_world/generation/district_blocks.gd")
var district_cache:Dictionary={}
const DESCRIPTION_CACHE_LIMIT: int = 128
var cache_descriptions: bool = false
var description_cache: Dictionary = {}
var description_order: Array[Vector2i] = []
const MAX_BUILDINGS: int = 8
const LOTS: Array[Vector2] = [Vector2(7,7),Vector2(25,7),Vector2(7,25),Vector2(25,25),Vector2(7,16),Vector2(25,16),Vector2(16,7),Vector2(16,25)]
const TYPES: Array[String] = ["house","shop","warehouse"]
const FOOTPRINTS: Array[Vector2] = [Vector2(5,6),Vector2(6,5),Vector2(7,7)]
const HEIGHTS: Array[float] = [3.0,3.2,4.2]
var world_seed: int
var regions: BiomeField
var roads: RoadNetwork
var heights: HeightField
var district_noise: FastNoiseLite

func _init(seed_value: int = 1,world_profile: Profile = null) -> void:
	world_seed = seed_value
	profile = world_profile
	regions = BiomeField.new(seed_value)
	roads = RoadNetwork.new(seed_value)
	heights = HeightField.new(seed_value)
	if profile!=null and profile.layout_id==Profile.TOWN_ID:
		pilot = Pilot.new(world_seed,roads,heights)
	district_noise = BiomeField.make_field(seed_value ^ 0x689ab,0.008,2)

# Road junctions act as settlement nuclei. Continuous falloff avoids uniform
# sprawl; original four lots remain exactly as in previous versions.
func neighborhood_at(p: Vector2) -> float:
	var distances: Vector2 = roads.distances_at(p.x,p.y)
	var proximity: float = 1.0-smoothstep(14.0,52.0,distances.length())
	var regional: float = smoothstep(-0.25,0.35,district_noise.get_noise_2d(p.x,p.y))
	return proximity*(0.50+0.50*regional)

func describe(cell: Vector2i) -> Array[Dictionary]:
	if cache_descriptions and description_cache.has(cell):
		return description_cache[cell].duplicate(true)
	var result: Array[Dictionary] = describe_frontage(cell)
	if profile!=null and profile.layout_id==Profile.TOWN_ID:
		result = District.apply(cell,result,District.for_cell(self,cell,district_cache))
	if cache_descriptions:
		if description_order.size()>=DESCRIPTION_CACHE_LIMIT: description_cache.erase(description_order.pop_front())
		description_order.append(cell)
		description_cache[cell] = result.duplicate(true)
		if district_cache.size()>DESCRIPTION_CACHE_LIMIT: district_cache.clear()
	return result

func secondary_streets(cell:Vector2i)->Array[Dictionary]:
	var empty:Array[Dictionary]=[]
	if profile==null or profile.layout_id!=Profile.TOWN_ID:return empty
	return District.streets_for(cell,District.for_cell(self,cell,district_cache))

func describe_frontage(cell: Vector2i) -> Array[Dictionary]:
	var result:Array[Dictionary]=describe_approved(cell)
	if profile!=null and profile.layout_id==Profile.TOWN_ID:
		result.append_array(Urban.for_cell(self,cell))
	return result

## Frozen C7.3 reservation source for the additive road-block planner.
func describe_approved(cell: Vector2i) -> Array[Dictionary]:
	var result:Array[Dictionary]=describe_base(cell)
	if profile!=null and profile.layout_id==Profile.TOWN_ID and not Pilot.AREA.has_point(cell):
		var module:Dictionary=Campus.module_for(self,cell,result)
		if not module.is_empty():result=Campus.reserve(result,module)
		var shared:Dictionary=Shared.for_cell(self,cell)
		if not shared.is_empty():
			var retained:Array[Dictionary]=[]
			for old in result:
				# Slot 10/12 may have been proposed by the old underscale
				# generator; neither proposal owns a new shared reservation.
				if old.id==shared.id or Parcels.conflicts_generic(old,shared):continue
				retained.append(old)
			result=retained
			result.append(shared)
		result=Parcels.rebuild(self,cell,result)
	return result

func describe_base(cell: Vector2i) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if profile!=null and not profile.contains(cell): return result
	if pilot!=null and Pilot.AREA.has_point(cell): return pilot.describe(cell)
	var origin: Vector2 = Vector2(cell)*Grid.CHUNK_SIZE
	for i in range(LOTS.size()):
		# Independent plot stream: changes to a neighboring plot cannot shift IDs.
		var rng = RandomNumberGenerator.new()
		rng.seed = hash([world_seed,cell.x,cell.y,i,0x6ab13])
		var p: Vector2 = origin+LOTS[i]+Vector2(rng.randf_range(-0.6,0.6),rng.randf_range(-0.6,0.6))
		var region: Dictionary = regions.describe(p.x,p.y)
		var distance: float = roads.distance_at(p.x,p.y)
		if distance>32.0: continue
		var probability: float = 0.07+float(region.structure_suitability)*0.86
		var neighborhood: float = neighborhood_at(p)
		if i>=4:
			if distance>23.0: continue
			probability = clampf(neighborhood*0.91+float(region.structure_suitability)*0.25,0.0,0.93)
		var zone = profile.zone_at(p) if profile!=null else null
		if zone!=null: probability = clampf(probability*zone.buildings,0.0,0.98)
		if rng.randf()>probability: continue
		var kind: int = 0
		if float(region.structure_suitability)>0.35 or (i>=4 and neighborhood>0.40):
			var choice: float = rng.randf()
			if choice>0.86: kind = 2
			elif choice>0.53: kind = 1
		if zone!=null and TYPES[kind] not in zone.allowed:
			kind = TYPES.find(zone.allowed[0])
		var footprint: Vector2 = FOOTPRINTS[kind]
		var overlap: bool = false
		for earlier in result:
			var delta: Vector2 = (p-earlier.position).abs()
			var separation: Vector2 = (footprint+earlier.footprint)*0.5+Vector2.ONE*0.8
			if delta.x<separation.x and delta.y<separation.y:
				overlap = true
				break
		if overlap: continue
		var distances: Vector2 = roads.distances_at(p.x,p.y)
		# Centerline meander derivative <= 0.058, so include cross-axis
		# displacement over the full rectangular footprint plus a 1 m gap.
		var clearance_x: float = footprint.x*0.5+footprint.y*0.5*0.058+1.0
		var clearance_z: float = footprint.y*0.5+footprint.x*0.5*0.058+1.0
		if distances.x<=RoadNetwork.HALF_WIDTH+RoadNetwork.SHOULDER+clearance_x: continue
		if distances.y<=RoadNetwork.HALF_WIDTH+RoadNetwork.SHOULDER+clearance_z: continue
		var low: float = INF
		var high: float = -INF
		for dx in [-0.5,0.0,0.5]:
			for dz in [-0.5,0.0,0.5]:
				var h: float = heights.height_at(p.x+float(dx)*footprint.x,p.y+float(dz)*footprint.y)
				low = minf(low,h)
				high = maxf(high,h)
		if high-low>1.25: continue
		var facing: Vector2 = Vector2.ZERO
		if distances.x<distances.y:
			var corridor: int = roundi((p.x-RoadNetwork.OFFSET)/RoadNetwork.INTERVAL)
			facing.x = signf(roads.centerline(0,corridor,p.y)-p.x)
		else:
			var corridor: int = roundi((p.y-RoadNetwork.OFFSET)/RoadNetwork.INTERVAL)
			facing.y = signf(roads.centerline(1,corridor,p.x)-p.y)
		result.append({
			"id":"building:%d:%d:%d" % [cell.x,cell.y,i],
			"cell":cell,"kind":TYPES[kind],"position":p,"footprint":footprint,
			"floor_y":high+0.20,"foundation_y":low-0.45,"height":HEIGHTS[kind],
			"facing":facing,"variant":rng.randi_range(0,2)
		})
		if zone!=null:
			result[-1]["loot_level"] = zone.loot
			result[-1]["zone_id"] = zone.id
			result[-1]["settlement_priority"] = zone.settlement_priority
			result[-1]["faction_presence"] = zone.factions
	upgrade_envelopes(result,origin)
	plan_residential_exteriors(result,origin)
	plan_external_house(result,origin,cell)
	plan_external_commercial(result,origin,cell)
	plan_external_fuel(result,origin,cell)
	plan_external_c4(result,origin,cell)
	return result

## Upgrade existing parcels after original deterministic generation. Never
## remove or renumber an old site, alter its facing, or consume its RNG stream.
func upgrade_envelopes(lots: Array[Dictionary],origin: Vector2) -> void:
	for lot in lots:
		var original: Vector2 = lot.footprint
		var kind: String = lot.kind
		var local_target: Vector2 = {"house":Vector2(6.5,8),"shop":Vector2(7,8),"warehouse":Vector2(10,10)}[kind]
		var target: Vector2 = Vector2(local_target.y,local_target.x) if absf(lot.facing.x)>0.5 else local_target
		target = target.max(original)
		var p: Vector2 = lot.position
		for blend in [1.0,0.65,0.35]:
			var size: Vector2 = original.lerp(target,blend).snapped(Vector2(0.25,0.25))
			if size==original: continue
			var half: Vector2 = size*0.5
			var local: Vector2 = p-origin
			if local.x-half.x<0.5 or local.y-half.y<0.5 or local.x+half.x>31.5 or local.y+half.y>31.5: continue
			var distances: Vector2 = roads.distances_at(p.x,p.y)
			if distances.x<=RoadNetwork.HALF_WIDTH+RoadNetwork.SHOULDER+half.x+half.y*0.058+1.0 or distances.y<=RoadNetwork.HALF_WIDTH+RoadNetwork.SHOULDER+half.y+half.x*0.058+1.0: continue
			var clear: bool = true
			for other in lots:
				if other.id==lot.id: continue
				var separation: Vector2 = (size+other.footprint)*0.5+Vector2.ONE*0.8
				var delta: Vector2 = (p-other.position).abs()
				if delta.x<separation.x and delta.y<separation.y:
					clear = false
					break
			if not clear: continue
			var low: float = INF
			var high: float = -INF
			for x in [-0.5,0.0,0.5]:
				for z in [-0.5,0.0,0.5]:
					var y: float = heights.height_at(p.x+float(x)*size.x,p.y+float(z)*size.y)
					low = minf(low,y)
					high = maxf(high,y)
			if high-low>1.25: continue
			lot.footprint = size
			lot.floor_y = high+0.20
			lot.foundation_y = low-0.45
			break
		lot["legacy_footprint"] = original
		lot["architecture_revision"] = 12
		lot.height = maxf(float(lot.height),float({"house":3.25,"shop":3.45,"warehouse":4.8}[kind]))

## Allocate exterior extensions after the original parcel layout. Never enlarge
## the navigable house envelope or change the original building identity.
func exterior_safe(rect:Rect2,lots:Array[Dictionary],site:String,origin:Vector2,claimed:Array[Rect2]) -> bool:
	if not Rect2(origin+Vector2.ONE*.20,Vector2.ONE*31.60).encloses(rect):return false
	for p in [rect.position,Vector2(rect.end.x,rect.position.y),rect.end,Vector2(rect.position.x,rect.end.y),rect.get_center()]:
		if roads.reserved(p.x,p.y,.30):return false
	for other in lots:
		if other.id==site:continue
		if rect.grow(.35).intersects(Rect2(other.position-other.footprint*.5,other.footprint)):return false
	for prior in claimed:
		if rect.grow(.20).intersects(prior):return false
	return true

func plan_residential_exteriors(lots:Array[Dictionary],origin:Vector2) -> void:
	var claimed:Array[Rect2]=[]
	for lot in lots:
		if lot.kind!="house":continue
		var front:Vector2=lot.facing
		var side:=Vector2(-front.y,front.x)
		var width:float=absf(side.x)*lot.footprint.x+absf(side.y)*lot.footprint.y
		var depth:float=absf(front.x)*lot.footprint.x+absf(front.y)*lot.footprint.y
		# Only parcels with full metric stair and landing clearance can be
		# two-storey. This does not change the existing plot or its identity.
		if world_seed==194 and width>=6.5 and depth>=8.0 and lot.get("zone_id","") in ["barrio","pueblo","periferia","colmados","clinica"] and posmod(hash([lot.id,0x5318]),4)==0:
			lot["regional_upper"]=true
			lot["urban_design"]=posmod(hash([lot.id,0x1a19]),3)
		lot["gallery_depth"]=.36
		for extension in [1.35,.95,.65]:
			var size:Vector2=side.abs()*(width-.20)+front.abs()*extension
			var p:Vector2=lot.position+front*(depth*.5+extension*.5)
			var rect:=Rect2(p-size*.5,size)
			if not exterior_safe(rect,lots,lot.id,origin,claimed):continue
			lot.gallery_depth=extension
			claimed.append(rect)
			break
		# Side forecourt, not a new building or an obstacle to NPC navigation.
		# Respect roads, chunk edges and all adjacent parcels.
		var preferred:float=1.0 if posmod(hash(lot.id),2)==0 else -1.0
		var found:bool=false
		for direction in [preferred,-preferred]:
			if found:break
			for court_width in [2.8,2.0,1.35]:
				var court_depth:float=minf(depth-.75,4.8)
				var size:Vector2=side.abs()*court_width+front.abs()*court_depth
				var p:Vector2=lot.position+side*direction*(width*.5+court_width*.5+.08)+front*(depth-court_depth)*.15
				var rect:=Rect2(p-size*.5,size)
				if not exterior_safe(rect,lots,lot.id,origin,claimed):continue
				lot["court_rect"]=rect
				claimed.append(rect)
				found=true
				break

## C1: a new, reserved plot ID. Do not move or replace existing buildings.
func plan_external_house(lots:Array[Dictionary],origin:Vector2,cell:Vector2i)->void:
	if profile==null or profile.layout_id!=Profile.TOWN_ID or lots.size()>=MAX_BUILDINGS: return
	if roads.distance_at(origin.x+16.0,origin.y+16.0)>38.0: return
	var claimed:Array[Rect2]=[]
	for lot in lots:
		var front:Vector2=lot.facing
		var depth:float=lot.footprint.dot(front.abs())
		var side:=Vector2(-front.y,front.x)
		var extension:float=float(lot.get("gallery_depth",0.36))+0.40
		var approach_size:Vector2=side.abs()*(lot.footprint.dot(side.abs())+0.8)+front.abs()*(extension+1.25)
		var approach:Vector2=lot.position+front*(depth*0.5+(extension+1.25)*0.5)
		claimed.append(Rect2(approach-approach_size*0.5,approach_size))
		if lot.has("court_rect"): claimed.append(lot.court_rect)
	for i in range(LOTS.size()):
		var p:Vector2=origin+LOTS[posmod(i+hash([world_seed,cell,0xc101]),LOTS.size())]
		var zone=profile.zone_at(p)
		if "house" not in zone.allowed or roads.distance_at(p.x,p.y)>26.0: continue
		var distances:Vector2=roads.distances_at(p.x,p.y)
		var front:Vector2=Vector2.ZERO
		if distances.x<distances.y:
			var corridor:int=roundi((p.x-RoadNetwork.OFFSET)/RoadNetwork.INTERVAL)
			front.x=signf(roads.centerline(0,corridor,p.y)-p.x)
		else:
			var corridor:int=roundi((p.y-RoadNetwork.OFFSET)/RoadNetwork.INTERVAL)
			front.y=signf(roads.centerline(1,corridor,p.x)-p.y)
		if front==Vector2.ZERO: continue
		for factor in [0.72,0.65,0.60]:
			var local_size:=Vector2(10.06153,11.8566)*float(factor)
			var footprint:=Vector2(local_size.y,local_size.x) if absf(front.x)>0.5 else local_size
			var rect:=Rect2(p-footprint*0.5,footprint)
			var approach_size:Vector2=front.abs()*2.5+Vector2(-front.y,front.x).abs()*2.4
			var approach:Vector2=p+front*(footprint.dot(front.abs())*0.5+1.25)
			if not exterior_safe(rect.grow(0.65),lots,"",origin,claimed): continue
			if not exterior_safe(Rect2(approach-approach_size*0.5,approach_size),lots,"",origin,claimed): continue
			var half:Vector2=footprint*0.5
			if distances.x<=RoadNetwork.HALF_WIDTH+RoadNetwork.SHOULDER+half.x+half.y*0.058+1.0 or distances.y<=RoadNetwork.HALF_WIDTH+RoadNetwork.SHOULDER+half.y+half.x*0.058+1.0: continue
			var low:float=INF
			var high:float=-INF
			for x in range(5):
				for z in range(5):
					var at:Vector2=rect.position+rect.size*Vector2(x/4.0,z/4.0)
					var y:float=heights.height_at(at.x,at.y)
					low=minf(low,y)
					high=maxf(high,y)
			if high-low>0.45: continue
			lots.append({"id":"building:%d:%d:8" % [cell.x,cell.y],"cell":cell,"kind":"house","position":p,"footprint":footprint,"floor_y":high+0.10,"foundation_y":low-0.45,"height":6.467843*float(factor),"facing":front,"variant":0,"architecture_revision":13,"external_asset":"vinish_boarded_house","external_scale":float(factor),"loot_level":zone.loot,"zone_id":zone.id,"settlement_priority":zone.settlement_priority,"faction_presence":zone.factions})
			return

## C2 adds a commercial lot only where C1 did not reserve a plot.
func plan_external_commercial(lots:Array[Dictionary],origin:Vector2,cell:Vector2i)->void:
	if profile==null or profile.layout_id!=Profile.TOWN_ID:return
	var has_house:bool=false
	for lot in lots:
		if lot.has("external_asset"):has_house=true
	# Preserve all R1 commercial placements, including their original site IDs.
	if not has_house:
		var offset:int=posmod(hash([world_seed,cell,0xc202]),ExternalCatalog.IDS.size())
		for i in range(ExternalCatalog.IDS.size()):
			var asset_id:String=ExternalCatalog.IDS[(offset+i)%ExternalCatalog.IDS.size()]
			if try_external_commercial(lots,origin,cell,asset_id):return
	# Larger industrial shells need interior-of-chunk plots, rather than only
	# the narrow residential lot grid. A C1 house may coexist if clear.
	if posmod(hash([world_seed,cell,0xc203]),3)==0:
		try_external_commercial(lots,origin,cell,"vinish_warehouse",true)

func plan_external_fuel(lots:Array[Dictionary],origin:Vector2,cell:Vector2i)->void:
	if profile==null or profile.layout_id!=Profile.TOWN_ID:return
	# Search a sparse independent stream; existing lot reservations remain
	# mandatory, but a commercial neighbour no longer vetoes the whole cell.
	if posmod(hash([world_seed,cell,0xc303]),3)==0:
		try_external_commercial(lots,origin,cell,"vinish_fuel",true)

## One extra C4 lot at most. The original streams finish first, and a
## stable hash assigns a preferred model without changing earlier lots.
func plan_external_c4(lots:Array[Dictionary],origin:Vector2,cell:Vector2i)->void:
	if profile==null or profile.layout_id!=Profile.TOWN_ID or lots.size()>=MAX_BUILDINGS:return
	if roads.distance_at(origin.x+16.0,origin.y+16.0)>38.0:return
	# Avoid turning the alpha into an uninterrupted city; independent per-cell roll.
	if posmod(hash([world_seed,cell,0xc404]),3)==0:return
	var offset:int=posmod(hash([world_seed,cell,0xc405]),ExternalCatalog.C4_IDS.size())
	var zone=profile.zone_at(origin+Vector2.ONE*16.0)
	for i in range(ExternalCatalog.C4_IDS.size()):
		var id:String=ExternalCatalog.C4_IDS[(offset+i)%ExternalCatalog.C4_IDS.size()]
		var item:Dictionary=ExternalCatalog.ITEMS[id]
		if str(item.kind) not in zone.allowed:continue
		# Cap unsuccessful work: try the first compatible type only, preserving
		# a fair chance for large structures in their own dedicated cells.
		try_external_commercial(lots,origin,cell,id,true)
		return

func try_external_commercial(lots:Array[Dictionary],origin:Vector2,cell:Vector2i,asset_id:String,large_plot:bool=false)->bool:
	var item:Dictionary=ExternalCatalog.ITEMS[asset_id]
	if profile==null or profile.layout_id!=Profile.TOWN_ID or lots.size()>=MAX_BUILDINGS: return false
	if roads.distance_at(origin.x+16.0,origin.y+16.0)>38.0: return false
	var claimed:Array[Rect2]=[]
	for lot in lots:
		var front:Vector2=lot.facing
		var depth:float=lot.footprint.dot(front.abs())
		var side:=Vector2(-front.y,front.x)
		var extension:float=float(lot.get("gallery_depth",0.36))+0.40
		var approach_size:Vector2=side.abs()*(lot.footprint.dot(side.abs())+0.8)+front.abs()*(extension+1.25)
		var approach:Vector2=lot.position+front*(depth*0.5+(extension+1.25)*0.5)
		claimed.append(Rect2(approach-approach_size*0.5,approach_size))
		if lot.has("court_rect"): claimed.append(lot.court_rect)
	var candidates:Array[Vector2]=LOTS.duplicate()
	if large_plot:
		candidates.clear()
		var offsets:Array[int]=[9,12,16,20,23]
		if asset_id=="vinish_fuel" or ExternalCatalog.C4_IDS.has(asset_id):offsets.assign([7,9,11,13,15,17,19,21,23,25])
		for x in offsets:
			for z in offsets:
				candidates.append(Vector2(x,z))
	for i in range(candidates.size()):
		var p:Vector2=origin+candidates[posmod(i+hash([world_seed,cell,0xc201]),candidates.size())]
		var zone=profile.zone_at(p)
		if str(item.kind) not in zone.allowed or roads.distance_at(p.x,p.y)>26.0: continue
		var distances:Vector2=roads.distances_at(p.x,p.y)
		var front:Vector2=Vector2.ZERO
		if distances.x<distances.y:
			var corridor:int=roundi((p.x-RoadNetwork.OFFSET)/RoadNetwork.INTERVAL)
			front.x=signf(roads.centerline(0,corridor,p.y)-p.x)
		else:
			var corridor:int=roundi((p.y-RoadNetwork.OFFSET)/RoadNetwork.INTERVAL)
			front.y=signf(roads.centerline(1,corridor,p.x)-p.y)
		if front==Vector2.ZERO: continue
		for factor in item.scales:
			var local_size:=Vector2(item.size.x,item.size.z)*float(factor)
			var footprint:=Vector2(local_size.y,local_size.x) if absf(front.x)>0.5 else local_size
			var rect:=Rect2(p-footprint*0.5,footprint)
			var approach_size:Vector2=front.abs()*2.5+Vector2(-front.y,front.x).abs()*2.4
			var approach:Vector2=p+front*(footprint.dot(front.abs())*0.5+1.25)
			if not exterior_safe(rect.grow(0.65),lots,"",origin,claimed): continue
			if not exterior_safe(Rect2(approach-approach_size*0.5,approach_size),lots,"",origin,claimed): continue
			var half:Vector2=footprint*0.5
			if distances.x<=RoadNetwork.HALF_WIDTH+RoadNetwork.SHOULDER+half.x+half.y*0.058+1.0 or distances.y<=RoadNetwork.HALF_WIDTH+RoadNetwork.SHOULDER+half.y+half.x*0.058+1.0: continue
			var low:float=INF
			var high:float=-INF
			for x in range(5):
				for z in range(5):
					var at:Vector2=rect.position+rect.size*Vector2(x/4.0,z/4.0)
					var y:float=heights.height_at(at.x,at.y)
					low=minf(low,y)
					high=maxf(high,y)
			# Same normal parcel grading budget; never flatten or raise terrain.
			var open_fuel:bool=asset_id=="vinish_fuel"
			if high-low>(0.45 if open_fuel else (0.85 if large_plot else 0.45)): continue
			var site_slot:int=int(item.get("slot",10 if open_fuel else 9))
			var site_floor:float=low-0.02 if open_fuel else high+0.10
			lots.append({"id":"building:%d:%d:%d" % [cell.x,cell.y,site_slot],"cell":cell,"kind":item.kind,"position":p,"footprint":footprint,"floor_y":site_floor,"foundation_y":low-0.45,"height":float(item.size.y)*float(factor),"facing":front,"variant":0,"architecture_revision":15 if ExternalCatalog.C4_IDS.has(asset_id) else 14,"external_asset":asset_id,"external_scale":float(factor),"loot_level":zone.loot,"zone_id":zone.id,"settlement_priority":zone.settlement_priority,"faction_presence":zone.factions})
			return true
	return false
