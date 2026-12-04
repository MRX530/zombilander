extends RefCounted
const Supplies = preload("res://scripts/open_world/survivors/supply_sites.gd")

const Routine = preload("res://scripts/open_world/survivors/resident_routine.gd")

static func choose(actor: Dictionary,threat: Vector2,allies: int,supplies: Supplies,assignment: Dictionary = {},hour: float = 12.0) -> Dictionary:
	var p: Vector2 = actor.position
	if threat.is_finite() and p.distance_to(threat)<9.0:
		var willing: bool = float(actor.hp)>35.0 and float(actor.fatigue)<85.0 and float(actor.courage)+0.12*float(allies)>=0.62
		if willing:
			return {"task":"fight","goal":threat}
		var away: Vector2 = (p-threat).normalized()
		if away.length_squared()<0.01: away = Vector2.RIGHT
		return {"task":"flee","goal":p+away*6.0}
	if not assignment.is_empty(): return Routine.choose(actor,assignment,hour,supplies)
	if float(actor.fatigue)>65.0 or (actor.task=="rest" and float(actor.fatigue)>20.0):
		return {"task":"rest","goal":actor.home}
	var resource: String = "water" if float(actor.thirst)>=float(actor.hunger) else "food"
	if int(actor[resource])==0:
		var site: String = supplies.nearest(p,resource)
		if site!="":
			return {"task":"scavenge","goal":supplies.active[site].position,"site":site,"resource":resource}
	# Collect small surpluses for barter without emptying all available stores.
	if actor.role=="scavenger" and int(actor.food)+int(actor.water)<3:
		var reserve: String = "food" if int(actor.food)<=int(actor.water) else "water"
		var source: String = supplies.nearest(p,reserve)
		if source=="":
			reserve = "water" if reserve=="food" else "food"
			source = supplies.nearest(p,reserve)
		if source!="": return {"task":"scavenge","goal":supplies.active[source].position,"site":source,"resource":reserve}
	if actor.task=="patrol" and p.distance_to(actor.goal)>0.7:
		return {"task":"patrol","goal":actor.goal}
	var angle: float = float(posmod(hash([actor.id,int(actor.clock/4.0)]),360))*PI/180.0
	var home: Vector2 = actor.home
	return {"task":"patrol","goal":home+Vector2(cos(angle),sin(angle))*6.0}

static func can_share(donor: Dictionary,recipient: Dictionary) -> bool:
	if (donor.group!=recipient.group and (donor.get("faction","")=="" or donor.get("faction","")!=recipient.get("faction",""))) or float(donor.generosity)<0.4 or donor.position.distance_squared_to(recipient.position)>4.0: return false
	return (int(donor.water)>1 and int(recipient.water)==0) or (int(donor.food)>1 and int(recipient.food)==0)

static func share(donor: Dictionary,recipient: Dictionary) -> bool:
	if not can_share(donor,recipient): return false
	for resource in ["water","food"]:
		if int(donor[resource])>1 and int(recipient[resource])==0:
			donor[resource] -= 1
			recipient[resource] += 1
			return true
	return false

static func aid(medic: Dictionary,recipient: Dictionary,job: String = "") -> bool:
	if (medic.role if job=="" else job)!="medic" or (medic.group!=recipient.group and (medic.get("faction","")=="" or medic.get("faction","")!=recipient.get("faction",""))) or medic.cooldown>0.0 or recipient.hp>=75.0 or medic.position.distance_to(recipient.position)>2.0: return false
	recipient.hp = minf(100.0,float(recipient.hp)+8.0*float(medic.skill))
	medic.cooldown = 8.0
	return true
