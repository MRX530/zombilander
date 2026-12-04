extends RefCounted
## Exterior camps at known supply points, not enterable building interiors.
const Inventory = preload("res://scripts/open_world/survival/inventory.gd")
const Supplies = preload("res://scripts/open_world/survivors/supply_sites.gd")
const COSTS: Array[Dictionary] = [{"wood":2,"cloth":1},{"wood":3,"scrap":2}]
var camps: Dictionary = {}

func upgrade(inventory: Inventory,supplies: Supplies,id: String,position: Vector2) -> bool:
	if not supplies.active.has(id) or position.distance_to(supplies.active[id].position)>2.4: return false
	var level: int = int(camps.get(id,0))
	if level>=COSTS.size() or not inventory.transact(COSTS[level],{}): return false
	camps[id] = level+1
	return true

func rest_bonus(supplies: Supplies,position: Vector2) -> float:
	var bonus: float = 0.0
	for id in supplies.active:
		if camps.has(id) and position.distance_to(supplies.active[id].position)<=2.4:
			bonus = maxf(bonus,1.0+0.6*int(camps[id]))
	return bonus

func snapshot() -> Dictionary:
	return camps.duplicate()
