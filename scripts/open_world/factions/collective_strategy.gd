extends RefCounted
## Local collective priorities derived from real residents, supplies and direct reports.
const INTERVAL: float = 2.0
var debt: float = INTERVAL
var plans: Dictionary = {}
var revisions: int = 0

func step(active: Dictionary,assignments: Dictionary,supplies,reports: Dictionary,dt: float) -> void:
	debt += dt
	if debt<INTERVAL: return
	debt = 0.0
	plans.clear()
	var sites: Dictionary = {}
	for id in active:
		if not assignments.has(id): continue
		var a: Dictionary = active[id]
		var r: Dictionary = assignments[id]
		var key: String = str(a.get("faction",""))+"|"+str(r.settlement)
		if not plans.has(key):
			plans[key] = {"population":0,"food":0,"water":0,"injured":0,"alerts":0,"priority":"routine","site":"","goal":r.home}
			sites[key] = {}
		var plan: Dictionary = plans[key]
		plan.population += 1
		plan.food += int(a.food)
		plan.water += int(a.water)
		if float(a.hp)<75.0: plan.injured += 1
		if reports.has(id):
			plan.alerts += 1
			plan.goal = reports[id].position
		if supplies.active.has(r.building): sites[key][r.building] = true
	for key in plans:
		var plan: Dictionary = plans[key]
		var low_food: int = 2147483647
		var low_water: int = 2147483647
		var food_site: String = ""
		var water_site: String = ""
		for site in sites[key]:
			var stock: Dictionary = supplies.stores[site]
			var food: int = int(stock.get("food",0))
			var water: int = int(stock.get("water",0))
			plan.food += food
			plan.water += water
			if food<low_food:
				low_food = food
				food_site = site
			if water<low_water:
				low_water = water
				water_site = site
		if plan.alerts>0: plan.priority = "defense"
		elif plan.water<plan.population*2 and plan.water<=plan.food:
			plan.priority = "water"
			plan.site = water_site
		elif plan.food<plan.population*2:
			plan.priority = "food"
			plan.site = food_site
		elif plan.injured>0: plan.priority = "medical"
	revisions += 1

func for_actor(actor: Dictionary,assignment: Dictionary) -> Dictionary:
	if assignment.is_empty(): return {}
	return plans.get(str(actor.get("faction",""))+"|"+str(assignment.settlement),{})

func stats() -> Dictionary:
	var counts: Dictionary = {}
	for plan in plans.values(): counts[plan.priority] = int(counts.get(plan.priority,0))+1
	return {"groups":plans.size(),"revisions":revisions,"priorities":counts}
