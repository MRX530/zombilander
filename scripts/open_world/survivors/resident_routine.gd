extends RefCounted
## Existing decision cadence only. No resource mutation or world scans.
const Supplies = preload("res://scripts/open_world/survivors/supply_sites.gd")

static func off_duty(hour: float,job: String) -> bool:
	return job!="guard" and (hour>=18.0 or hour<6.0)

static func night(hour: float) -> bool:
	return hour>=20.0 or hour<6.0

static func work_position(resident: Dictionary,supplies: Supplies) -> Vector2:
	return supplies.active.get(resident.building,{}).get("work_position",resident.home)

static func patrol_point(actor: Dictionary,resident: Dictionary) -> Vector2:
	var home: Vector2 = resident.get("home",actor.home)
	var near := Rect2(home-Vector2.ONE*6.0,Vector2.ONE*12.0)
	var bounds: Rect2 = resident.get("bounds",near)
	var area := bounds.grow(3.0).intersection(near)
	if not area.has_area(): area = near
	var corners: Array[Vector2] = [area.position,Vector2(area.end.x,area.position.y),area.end,Vector2(area.position.x,area.end.y)]
	return corners[posmod(hash(actor.id)+floori(float(actor.clock)/12.0),4)]

static func choose(actor: Dictionary,resident: Dictionary,hour: float,supplies: Supplies) -> Dictionary:
	var home: Vector2 = resident.home
	var job: String = resident.job
	var p: Vector2 = actor.position
	var asleep: bool = night(hour)
	var returning: bool = off_duty(hour,job)
	var guard_shift: bool = job=="guard" and asleep
	# Existing safety and survival requirements override schedules.
	if actor.fatigue>85.0 or (actor.task=="rest" and actor.fatigue>20.0) or (not guard_shift and actor.fatigue>65.0):
		return {"task":"rest","goal":home}
	var resource: String = "water" if actor.thirst>=actor.hunger else "food"
	if int(actor[resource])==0 and actor[("thirst" if resource=="water" else "hunger")]>=55.0:
		var site: String = supplies.nearest(p,resource)
		if site!="": return {"task":"scavenge","goal":supplies.active[site].position,"site":site,"resource":resource}
	if returning:
		return {"task":"rest" if asleep else "return_home","goal":home}
	if job=="guard":
		return {"task":"patrol","goal":patrol_point(actor,resident)}
	if job in ["merchant","medic","worker"]:
		return {"task":"patrol","goal":work_position(resident,supplies)}
	# Recolector collects only from finite existing stores, then returns.
	if int(actor.food)+int(actor.water)<3:
		var reserve: String = "food" if int(actor.food)<=int(actor.water) else "water"
		var site: String = supplies.nearest(p,reserve,resident.building)
		if site=="":
			reserve = "water" if reserve=="food" else "food"
			site = supplies.nearest(p,reserve,resident.building)
		if site!="": return {"task":"scavenge","goal":supplies.active[site].position,"site":site,"resource":reserve}
	return {"task":"patrol","goal":home}
