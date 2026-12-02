extends RefCounted
const Supplies = preload("res://scripts/open_world/survivors/supply_sites.gd")
const MAX_STOCK: int = 12
var deliveries: int = 0
var trades: int = 0
var inspections: int = 0
var next_work: Dictionary = {}

func prune(active: Dictionary) -> void:
	for id in next_work.keys():
		if not active.has(id): next_work.erase(id)

func choose(actor: Dictionary,assignment: Dictionary,supplies: Supplies,trade: Dictionary,hour: float,group_plan: Dictionary = {}) -> Dictionary:
	if assignment.is_empty() or actor.hp<45.0 or actor.fatigue>=75.0 or actor.hunger>=80.0 or actor.thirst>=80.0: return {}
	var job: String = assignment.job
	var home: String = assignment.building
	if not supplies.active.has(home): return {}
	var night: bool = hour>=20.0 or hour<6.0
	if night and job!="guard": return {}
	if job=="guard" and group_plan.get("priority","")=="defense":
		var warning: Vector2 = group_plan.goal
		# Move to a nearby observation point, not blindly to the reported enemy.
		var offset: Vector2 = (actor.position-warning).normalized()
		if offset==Vector2.ZERO: offset = Vector2.RIGHT
		return {"task":"watch","goal":warning+offset*4.0}
	if job=="merchant" and not trade.is_empty(): return trade
	if job=="scavenger" or job=="worker":
		var priority: String = group_plan.get("priority","")
		var destination: String = group_plan.get("site","")
		if priority in ["food","water"] and supplies.active.has(destination):
			if int(actor[priority])>=2 and int(supplies.stores[destination].get(priority,0))<4:
				return {"task":"deliver","goal":supplies.active[destination].position,"site":destination,"resource":priority}
			if job=="scavenger" and int(actor[priority])<2:
				var source: String = supplies.nearest(actor.position,priority,destination)
				if source!="": return {"task":"scavenge","goal":supplies.active[source].position,"site":source,"resource":priority}
		# Transfer real existing goods; personal reserves remain untouched.
		for resource in ["water","food"]:
			if int(actor[resource])>=2 and int(supplies.stores[home].get(resource,0))<4:
				return {"task":"deliver","goal":supplies.active[home].position,"site":home,"resource":resource}
		if job=="scavenger":
			for resource in ["water","food"]:
				if int(actor[resource])>=2 or int(supplies.stores[home].get(resource,0))>=4: continue
				var source: String = supplies.nearest(actor.position,resource,home)
				if source!="": return {"task":"scavenge","goal":supplies.active[source].position,"site":source,"resource":resource}
	if float(actor.clock)<float(next_work.get(actor.id,0.0)): return {}
	if job=="worker":
		return {"task":"inspect","goal":supplies.active[home].position,"site":home}
	if job=="guard":
		var bounds: Rect2 = assignment.bounds.grow(1.5)
		var corners: Array[Vector2] = [bounds.position,Vector2(bounds.end.x,bounds.position.y),bounds.end,Vector2(bounds.position.x,bounds.end.y)]
		var i: int = posmod(hash(actor.id)+floori(float(actor.clock)/8.0),4)
		return {"task":"watch","goal":corners[i]}
	return {}

func deliver(actor: Dictionary,decision: Dictionary,supplies: Supplies) -> bool:
	var resource: String = decision.resource
	var site: String = decision.site
	if resource not in ["food","water"] or int(actor[resource])<2 or not supplies.active.has(site): return false
	if int(supplies.stores[site].get(resource,0))>=MAX_STOCK: return false
	if not supplies.deposit(site,resource): return false
	actor[resource] -= 1
	deliveries += 1
	return true

func inspect(actor: Dictionary) -> void:
	next_work[actor.id] = float(actor.clock)+15.0
	inspections += 1

func stats() -> Dictionary:
	return {"deliveries":deliveries,"trades":trades,"inspections":inspections}
