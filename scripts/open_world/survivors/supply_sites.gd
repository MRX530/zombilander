extends RefCounted
## Finite per-building stores; stable IDs, no automatic refill.
var stores: Dictionary = {}
var active: Dictionary = {}

func sync(cells: Dictionary,available: Dictionary,seed_value: int) -> void:
	active.clear()
	for cell in available:
		if not cells.has(cell): continue
		for building in cells[cell].buildings:
			var id: String = building.id
			if not stores.has(id):
				var rng = RandomNumberGenerator.new()
				rng.seed = hash([seed_value,id,0x5b23])
				var bonus: int = (4 if building.kind!="house" else 0)+maxi(0,int(building.get("loot_level",1))-1)
				stores[id] = {"food":rng.randi_range(1,4)+bonus,"water":rng.randi_range(1,4)+bonus,"wood":rng.randi_range(2,5),"scrap":rng.randi_range(1,4)+bonus,"cloth":rng.randi_range(1,3),"herbs":rng.randi_range(0,2),"antiseptic":rng.randi_range(0,1),"dirty_water":rng.randi_range(0,2),"seeds":rng.randi_range(1,3),"fuel":rng.randi_range(0,2)}
			var point: Vector2 = entrance(building)
			active[id] = {"position":point,"cell":cell,"kind":building.kind}

static func entrance(building: Dictionary) -> Vector2:
	var front: Vector2 = building.facing
	var footprint: Vector2 = building.footprint
	var depth: float = footprint.x*0.5 if absf(front.x)>0.5 else footprint.y*0.5
	return building.position+front*(depth+1.25)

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
