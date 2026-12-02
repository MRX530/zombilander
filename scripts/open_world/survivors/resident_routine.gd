extends RefCounted
## Existing decision cadence only. No resource mutation or world scans.
const Supplies = preload("res://scripts/open_world/survivors/supply_sites.gd")

static func choose(actor: Dictionary,resident: Dictionary,hour: float,supplies: Supplies) -> Dictionary:
	var home: Vector2 = resident.home
	var job: String = resident.job
	var p: Vector2 = actor.position
	var night: bool = hour>=20.0 or hour<6.0
	var evening: bool = hour>=18.0 and hour<20.0
	var guard_shift: bool = job=="guard" and night
	# Existing safety and survival requirements override schedules.
	if actor.fatigue>85.0 or (actor.task=="rest" and actor.fatigue>20.0) or (not guard_shift and actor.fatigue>65.0):
		return {"task":"rest","goal":home}
	var resource: String = "water" if actor.thirst>=actor.hunger else "food"
	if int(actor[resource])==0 and (actor[("thirst" if resource=="water" else "hunger")]>=55.0 or (not night and not evening and job=="scavenger")):
		var site: String = supplies.nearest(p,resource)
		if site!="": return {"task":"scavenge","goal":supplies.active[site].position,"site":site,"resource":resource}
	if (night or evening) and not guard_shift:
		return {"task":"rest" if night else "patrol","goal":home}
	if job=="guard":
		var bounds: Rect2 = resident.bounds.grow(1.5)
		var corners: Array[Vector2] = [bounds.position,Vector2(bounds.end.x,bounds.position.y),bounds.end,Vector2(bounds.position.x,bounds.end.y)]
		var index: int = posmod(hash(actor.id)+floori(float(actor.clock)/12.0),4)
		return {"task":"patrol","goal":corners[index]}
	if job=="merchant" or job=="medic" or job=="worker":
		return {"task":"patrol","goal":home}
	# Recolector collects only from finite existing stores, then returns.
	if int(actor.food)+int(actor.water)<3:
		var reserve: String = "food" if int(actor.food)<=int(actor.water) else "water"
		var site: String = supplies.nearest(p,reserve)
		if site=="": 
			reserve = "water" if reserve=="food" else "food"
			site = supplies.nearest(p,reserve)
		if site!="": return {"task":"scavenge","goal":supplies.active[site].position,"site":site,"resource":reserve}
	return {"task":"patrol","goal":home}
