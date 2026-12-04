extends RefCounted
const Inventory = preload("res://scripts/open_world/survival/inventory.gd")
const Supplies = preload("res://scripts/open_world/survivors/supply_sites.gd")
const REACH: float = 2.4
const ITEMS: Array[String] = ["food","water","wood","scrap","cloth","herbs","antiseptic","dirty_water","seeds","fuel"]

func nearby(supplies: Supplies,position: Vector2) -> String:
	var selected: String = ""
	var distance: float = REACH*REACH
	for id in supplies.active:
		var p: Vector2 = supplies.active[id].position
		var d: float = position.distance_squared_to(p)
		if d<=distance:
			distance = d
			selected = id
	return selected

func collect(inventory: Inventory,supplies: Supplies,position: Vector2,site: String,item: String) -> bool:
	if not ITEMS.has(item) or not supplies.active.has(site): return false
	if position.distance_to(supplies.active[site].position)>REACH: return false
	if not supplies.stores.has(site) or int(supplies.stores[site].get(item,0))<=0: return false
	if not inventory.add(item): return false
	if not supplies.take(site,item):
		inventory.remove(item)
		return false
	return true
