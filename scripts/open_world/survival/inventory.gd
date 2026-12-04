extends RefCounted
## Integer quantities and strict weight capacity. Transactions are all-or-nothing.
const WEIGHTS: Dictionary = {"food":0.4,"water":0.5,"wood":0.8,"scrap":0.6,"cloth":0.15,"bandage":0.2,"reinforced_bat":1.8,"axe":2.2,"spear":1.6,"raw_meat":0.45,"cooked_meat":0.40,"dirty_water":0.50,"antiseptic":0.15,"herbs":0.10,"charcoal":0.20,"seeds":0.05,"fuel":0.8,"splint":0.3}
var capacity: float = 15.0
var items: Dictionary = {"food":2,"water":2,"wood":0,"scrap":0,"cloth":0,"bandage":1,"reinforced_bat":0,"axe":0,"spear":0,"raw_meat":0,"cooked_meat":0,"dirty_water":0,"antiseptic":0,"herbs":0,"charcoal":0,"seeds":0,"fuel":0,"splint":0}

func count(item: String) -> int:
	return int(items.get(item,0))

func weight_of(values: Dictionary) -> float:
	var total: float = 0.0
	for item in values: total += float(values[item])*float(WEIGHTS.get(item,0.0))
	return total

func weight() -> float:
	return weight_of(items)

func transact(cost: Dictionary,output: Dictionary) -> bool:
	var next: Dictionary = items.duplicate()
	for item in cost:
		if not WEIGHTS.has(item) or not cost[item] is int or int(cost[item])<=0 or count(item)<int(cost[item]): return false
		next[item] -= cost[item]
	for item in output:
		if not WEIGHTS.has(item) or not output[item] is int or int(output[item])<=0: return false
		next[item] = int(next.get(item,0))+int(output[item])
		# Save validation and crafting already require unique weapons. Enforce
		# the same invariant at the shared inventory transaction boundary.
		if item in ["reinforced_bat","axe","spear"] and int(next[item])>1: return false
	if weight_of(next)>capacity+0.0001: return false
	items = next
	return true

func add(item: String,amount: int = 1) -> bool:
	return transact({},{item:amount})

func remove(item: String,amount: int = 1) -> bool:
	return transact({item:amount},{})

func snapshot() -> Dictionary:
	return {"capacity":capacity,"items":items.duplicate()}
