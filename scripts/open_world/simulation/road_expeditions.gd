extends RefCounted
## The clock advances the cargo and route even when no visual is streamed.
const Grid = preload("res://scripts/open_world/core/chunk_coordinates.gd")
const Roads = preload("res://scripts/open_world/generation/road_network.gd")
const World = preload("res://scripts/open_world/chunk_world.gd")
const Sites = preload("res://scripts/open_world/survivors/supply_sites.gd")
const Journal = preload("res://scripts/open_world/simulation/event_journal.gd")
const MAX_SITES := 64
const DEPARTURE_INTERVAL := 24
const SPEED := 1.65
const TRADE := "caravan"
const SALVAGE := "salvage"
const GOODS := {TRADE:["food","water"],SALVAGE:["scrap","wood","cloth"]}
var sites: Dictionary = {}
var trips: Dictionary = {}
var next_departure: int = 0

func tick(world: World,stock: Sites,now: int,hour: float,journal: Journal) -> void:
	for kind in trips.keys():
		progress_trip(kind,stock,now,journal)
	# Older trips finish, but new autonomous worlds use actual survivor IDs
	# instead of the old anonymous two-person presentation groups.
	if world.profile!=null and world.profile.population_revision>=3: return
	if now<next_departure: return
	next_departure = now+DEPARTURE_INTERVAL
	remember_sites(world,stock)
	if hour>=17.0 or hour<6.0: return
	for kind in GOODS:
		if not trips.has(kind): depart(kind,world,stock,now,journal)

func remember_sites(_world: World,stock: Sites) -> void:
	var ids := stock.active.keys()
	ids.sort()
	for id in ids:
		var site: Dictionary = stock.active[id]
		if site.get("kind","") not in ["shop","warehouse"]: continue
		if sites.has(id): continue
		if sites.size()>=MAX_SITES:
			for oldest in sites.keys():
				if not stock.active.has(oldest) and not in_use(oldest):
					sites.erase(oldest)
					break
		if sites.size()<MAX_SITES:
			sites[id] = site.position

func in_use(site: String) -> bool:
	for trip in trips.values():
		if trip.source==site or trip.destination==site: return true
	return false

func depart(kind: String,world: World,stock: Sites,now: int,journal: Journal) -> void:
	var best: Dictionary = {}
	var best_score := -INF
	for source in stock.active:
		if not sites.has(source) or in_use(source): continue
		var a: Vector2 = sites[source]
		for destination in sites:
			if destination==source or in_use(destination): continue
			var b: Vector2 = sites[destination]
			var distance := a.distance_to(b)
			if distance<56.0 or distance>350.0: continue
			var crosses_zone: bool = world.profile!=null and world.profile.zone_index(a)!=world.profile.zone_index(b)
			var supplier: String = source if kind==TRADE else destination
			var receiver: String = destination if kind==TRADE else source
			var from: Dictionary = stock.stores.get(supplier,{})
			var to: Dictionary = stock.stores.get(receiver,{})
			for item in GOODS[kind]:
				var surplus := int(from.get(item,0))-int(to.get(item,0))
				if int(from.get(item,0))<3 or surplus<2: continue
				var score := (40.0 if crosses_zone else 0.0)+float(surplus)*2.0-distance*0.04
				if score>best_score or (is_equal_approx(score,best_score) and source+destination<best.source+best.destination):
					best = {"source":source,"destination":destination,"item":item}
					best_score = score
	if best.is_empty(): return
	var route := make_route(world.world_seed,sites[best.source],sites[best.destination])
	for point in route:
		if not world.permits(Grid.cell_at(point)): return
	best["route"] = route
	best["segment"] = 0
	best["offset"] = 0.0
	best["cargo"] = 0
	best["returning"] = false
	if kind==TRADE:
		best.cargo = mini(3,int(stock.stores[best.source][best.item])-1)
		stock.stores[best.source][best.item] -= best.cargo
	trips[kind] = best
	journal.record(now,kind+"_departed",Grid.cell_at(route[0]),details(best))

func progress_trip(kind: String,stock: Sites,now: int,journal: Journal) -> void:
	var trip: Dictionary = trips[kind]
	var route: PackedVector2Array = trip.route
	var remaining := SPEED
	while remaining>0.0 and int(trip.segment)<route.size()-1:
		var i: int = trip.segment
		var length := route[i].distance_to(route[i+1])
		var consumed := minf(maxf(0.0,length-float(trip.offset)),remaining)
		trip.offset += consumed
		remaining -= consumed
		if float(trip.offset)+0.00001<length: break
		trip.segment += 1
		trip.offset = 0.0
	if int(trip.segment)<route.size()-1: return
	if kind==SALVAGE and not trip.returning:
		var supplier: Dictionary = stock.stores[trip.destination]
		trip.cargo = clampi(int(supplier.get(trip.item,0))-1,0,3)
		supplier[trip.item] = int(supplier.get(trip.item,0))-trip.cargo
		trip.returning = true
		trip.segment = 0
		route.reverse()
		trip.route = route
		journal.record(now,kind+"_collected",Grid.cell_at(route[0]),details(trip))
		return
	var recipient: String = trip.source if trip.returning else trip.destination
	var destination: Dictionary = stock.stores[recipient]
	destination[trip.item] = int(destination.get(trip.item,0))+int(trip.cargo)
	journal.record(now,kind+"_arrived",Grid.cell_at(route[-1]),details(trip))
	trips.erase(kind)

static func details(trip: Dictionary) -> Dictionary:
	return {"source":trip.source,"destination":trip.destination,"item":trip.item,"cargo":trip.cargo}

static func make_route(seed_value: int,source: Vector2,destination: Vector2) -> PackedVector2Array:
	var roads := Roads.new(seed_value)
	var a := Vector2i(((source-Vector2.ONE*Roads.OFFSET)/Roads.INTERVAL).round())
	var b := Vector2i(((destination-Vector2.ONE*Roads.OFFSET)/Roads.INTERVAL).round())
	var route := PackedVector2Array([source])
	var start := junction(roads,a)
	var end := junction(roads,b)
	var turn := junction(roads,Vector2i(b.x,a.y))
	append_approach(route,roads,a,source,start,false)
	append_road(route,roads,1,a.y,start.x,turn.x)
	append_road(route,roads,0,b.x,turn.y,end.y)
	append_approach(route,roads,b,destination,end,true)
	return route

static func append_approach(route: PackedVector2Array,roads: Roads,corridor: Vector2i,site: Vector2,crossing: Vector2,leaving: bool) -> void:
	var axis := 0 if absf(site.x-crossing.x)<absf(site.y-crossing.y) else 1
	var parallel := 1-axis
	append_road(route,roads,axis,corridor[axis],crossing[parallel] if leaving else site[parallel],site[parallel] if leaving else crossing[parallel])
	if leaving: route.append(site)

static func junction(roads: Roads,corridor: Vector2i) -> Vector2:
	var p := Vector2(corridor)*Roads.INTERVAL+Vector2.ONE*Roads.OFFSET
	for i in range(4):
		p.x = roads.centerline(0,corridor.x,p.y)
		p.y = roads.centerline(1,corridor.y,p.x)
	return p

static func append_road(route: PackedVector2Array,roads: Roads,axis: int,corridor: int,start: float,end: float) -> void:
	var steps := maxi(1,ceili(absf(end-start)/7.0))
	for i in range(steps+1):
		var along := lerpf(start,end,float(i)/float(steps))
		var cross := roads.centerline(axis,corridor,along)
		var point := Vector2(cross,along) if axis==0 else Vector2(along,cross)
		if route[-1].distance_squared_to(point)>0.0001: route.append(point)

func sample(kind: String,fraction: float,lag: float = 0.0) -> Dictionary:
	var trip: Dictionary = trips[kind]
	var path: PackedVector2Array = trip.route
	var i: int = trip.segment
	var offset: float = float(trip.offset)+clampf(fraction,0.0,1.0)*SPEED-lag
	while offset<0.0 and i>0:
		i -= 1
		offset += path[i].distance_to(path[i+1])
	while i<path.size()-2 and offset>path[i].distance_to(path[i+1]):
		offset -= path[i].distance_to(path[i+1])
		i += 1
	var heading := path[i].direction_to(path[i+1])
	return {"position":path[i]+heading*clampf(offset,0.0,path[i].distance_to(path[i+1])),"heading":heading}

func snapshot() -> Dictionary:
	var records: Dictionary = {}
	for kind in trips:
		records[kind] = trips[kind].duplicate()
		records[kind].erase("route")
	return {"sites":sites.duplicate(),"trips":records,"next":next_departure}

func restore(data,world: World,stock: Sites) -> bool:
	if not data is Dictionary: return false
	var saved_sites = data.get("sites",{})
	var saved_trips = data.get("trips",{})
	var next = data.get("next",0)
	if not saved_sites is Dictionary or saved_sites.size()>MAX_SITES or not saved_trips is Dictionary or saved_trips.size()>2: return false
	if not next is int or next<0: return false
	for site in saved_sites:
		var p = saved_sites[site]
		if not site is String or not stock.stores.has(site) or not p is Vector2 or not p.is_finite() or absf(p.x)>100000000.0 or absf(p.y)>100000000.0 or not world.permits(Grid.cell_at(p)): return false
	var restored: Dictionary = {}
	for kind in saved_trips:
		var trip = saved_trips[kind]
		if not GOODS.has(kind) or not trip is Dictionary: return false
		if not saved_sites.has(trip.get("source")) or not saved_sites.has(trip.get("destination")) or trip.source==trip.destination: return false
		if not trip.get("item") in GOODS[kind] or not trip.get("cargo") is int or trip.cargo<0 or trip.cargo>3: return false
		if not trip.get("returning") is bool or (kind==TRADE and trip.returning) or (kind==SALVAGE and not trip.returning and trip.cargo!=0): return false
		var distance: float = saved_sites[trip.source].distance_to(saved_sites[trip.destination])
		if distance<56.0 or distance>350.0: return false
		var route := make_route(world.world_seed,saved_sites[trip.source],saved_sites[trip.destination])
		for p in route:
			if not world.permits(Grid.cell_at(p)): return false
		if trip.returning: route.reverse()
		if not trip.get("segment") is int or trip.segment<0 or trip.segment>=route.size()-1: return false
		var offset = trip.get("offset")
		if not (offset is int or offset is float) or not is_finite(float(offset)) or offset<0 or offset>route[trip.segment].distance_to(route[trip.segment+1]): return false
		restored[kind] = trip.duplicate()
		restored[kind]["route"] = route
	sites = saved_sites.duplicate()
	trips = restored
	next_departure = next
	return true
