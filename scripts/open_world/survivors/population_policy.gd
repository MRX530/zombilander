extends RefCounted
## A fixed population distribution independent of player position.
## Uninhabited lots are intentional. Actual people are never removed merely
## because a sector becomes visible or the player moves away.
static func budget(seed_value: int,cell: Vector2i,buildings: Array[Dictionary],has_roster: bool) -> int:
	if buildings.is_empty(): return 0
	var priority: int = 0
	var supported: bool = false
	var hub: bool = false
	for b in buildings:
		if b.kind=="church": continue
		priority = maxi(priority,int(b.get("settlement_priority",1)))
		supported = supported or bool(b.get("faction_presence",true))
		hub = hub or b.kind=="shop" or b.kind=="warehouse"
	var roll: int = posmod(hash([seed_value,cell.x,cell.y,0x147d]),100)
	var chance: int = 12 if not supported else (42 if has_roster and hub else (30 if has_roster else 20))
	if roll>=chance: return 0
	return 2 if supported and priority>=3 and hub and roll<8 else 1

static func indoors(actor: Dictionary) -> bool:
	return not str(actor.get("sheltered_site","")).is_empty()

static func wants_shelter(actor: Dictionary,hour: float) -> bool:
	if actor.hp<=0.0 or actor.task in ["fight","flee","assist","trade","scavenge","deliver"]: return false
	if actor.hunger>=75.0 and actor.food==0 or actor.thirst>=75.0 and actor.water==0: return false
	var guard: bool = actor.role=="guard"
	if actor.fatigue>=65.0 or hour>=19.0 or hour<6.0: return not guard or actor.fatigue>=80.0
	# Stagger quiet hours by identity, not player proximity.
	var start: int = 8+posmod(hash(actor.id),7)
	return not guard and hour>=float(start) and hour<float(start+4)

static func can_leave(actor: Dictionary,hour: float) -> bool:
	if actor.hp<=0.0: return true
	if actor.hunger>=75.0 and actor.food==0 or actor.thirst>=75.0 and actor.water==0: return true
	var start: int = 8+posmod(hash(actor.id),7)
	return actor.fatigue<=30.0 and hour>=6.0 and hour<19.0 and (hour<float(start) or hour>=float(start+4))
