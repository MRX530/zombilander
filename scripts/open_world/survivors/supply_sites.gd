extends RefCounted
## Finite per-building stores; stable IDs, no automatic refill.
const ExplorationSites = preload("res://scripts/open_world/generation/exploration_sites.gd")
const History = preload("res://scripts/open_world/generation/site_history.gd")
const Architecture = preload("res://scripts/open_world/generation/building_architecture.gd")
const InteriorTypes = preload("res://scripts/open_world/survival/interior_types.gd")
const SPECIALTY_STOCK := {
	"pharmacy":{"antiseptic":2,"herbs":2},
	"clinic":{"antiseptic":3,"cloth":2},
	"hardware":{"wood":3,"scrap":3},
	"warehouse":{"fuel":2,"scrap":2},
}
var stores: Dictionary = {}
var active: Dictionary = {}

func sync(cells: Dictionary,available: Dictionary,seed_value: int) -> void:
	active.clear()
	for cell in available:
		if not cells.has(cell): continue
		for building in cells[cell].buildings:
			if building.kind=="church": continue
			var id: String = building.id
			if active.has(id):continue
			var interior_kind := InteriorTypes.classify(building)
			var history: String = History.describe(seed_value,id,building.kind)
			var landmark: String = ExplorationSites.key(building)
			if not stores.has(id):
				var rng = RandomNumberGenerator.new()
				rng.seed = hash([seed_value,id,0x5b23])
				var bonus: int = (4 if building.kind!="house" else 0)+maxi(0,int(building.get("loot_level",1))-1)
				stores[id] = {"food":rng.randi_range(1,4)+bonus,"water":rng.randi_range(1,4)+bonus,"wood":rng.randi_range(2,5),"scrap":rng.randi_range(1,4)+bonus,"cloth":rng.randi_range(1,3),"herbs":rng.randi_range(0,2),"antiseptic":rng.randi_range(0,1),"dirty_water":rng.randi_range(0,2),"seeds":rng.randi_range(1,3),"fuel":rng.randi_range(0,2)}
				if building.has("zone_id"):
					var levels: Dictionary = SPECIALTY_STOCK.get(interior_kind,{})
					for item in levels: stores[id][item] += levels[item]
				History.initial_stock(stores[id],history,building.kind)
				ExplorationSites.stock(stores[id],landmark,history)
			var point: Vector2 = entrance(building)
			active[id] = {"position":point,"work_position":point+building.facing*2.6,"cell":building.cell,"kind":building.kind,"interior_kind":interior_kind,"regional_house":building.kind=="house" and not building.get("scale_v3",false) and not building.has("external_asset"),"architecture":Architecture.describe(building),"front":building.facing,"threshold":point-building.facing*1.25,"floor_y":building.floor_y,"history":history,"landmark":landmark,"campus_id":building.get("campus_id",""),"campus_wing":building.get("campus_wing",-1)}

static func entrance(building: Dictionary) -> Vector2:
	var front: Vector2 = building.facing
	var footprint: Vector2 = building.footprint
	var depth: float = footprint.x*0.5 if absf(front.x)>0.5 else footprint.y*0.5
	return building.position+front*(float(building.get("door_depth",depth))+1.25)

## The facade itself, rather than the center of an arbitrary loot radius.
func entry_nearby(position: Vector2,reach: float = 3.0) -> String:
	var best: String = ""
	var distance: float = reach*reach
	for id in active:
		var data: Dictionary = active[id]
		var point: Vector2 = data.get("threshold",data.position)
		var front: Vector2 = data.get("front",Vector2.ZERO)
		var offset: Vector2 = position-point
		if front.length_squared()>0.5:
			if offset.dot(front)<-0.12: continue
			var side: Vector2 = Vector2(-front.y,front.x)
			var door_width: float = float(data.get("architecture",{}).get("door",Vector2(1.4,2.0)).x)
			if absf(offset.dot(side))>door_width*0.5+1.15: continue
		var d: float = offset.length_squared()
		if d<distance or (is_equal_approx(d,distance) and (best=="" or id<best)):
			distance = d
			best = id
	return best

func nearest(position: Vector2,resource: String,exclude: String = "") -> String:
	var best: String = ""
	var distance: float = INF
	for id in active:
		if id==exclude or int(stores[id].get(resource,0))<=0: continue
		var p: Vector2 = active[id].position
		var d: float = position.distance_squared_to(p)
		if d<distance:
			best = id
			distance = d
	return best

func take(id: String,resource: String) -> bool:
	if not active.has(id) or not stores.has(id) or int(stores[id].get(resource,0))<=0: return false
	stores[id][resource] -= 1
	return true

func deposit(id: String,resource: String) -> bool:
	if resource not in ["food","water"] or not active.has(id) or not stores.has(id): return false
	stores[id][resource] = int(stores[id].get(resource,0))+1
	return true
