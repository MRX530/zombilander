extends RefCounted
## Scores are deterministic, bounded preferences, not probabilities.
const Supplies = preload("res://scripts/open_world/survivors/supply_sites.gd")
const Routine = preload("res://scripts/open_world/survivors/resident_routine.gd")
const Legacy = preload("res://scripts/open_world/survivors/survivor_decisions.gd")
const SWITCH_MARGIN: float = 0.10

static func offer(options: Array[Dictionary],decision: Dictionary,score: float) -> void:
	var item: Dictionary = decision.duplicate()
	item["utility"] = clampf(score,0.0,1.0)
	options.append(item)

static func select(options: Array[Dictionary],previous: Dictionary) -> Dictionary:
	var best: Dictionary = options[0]
	var retained: Dictionary = {}
	for option in options:
		if float(option.utility)>float(best.utility): best = option
		if option.task==previous.get("task","") and option.get("resource","")==previous.get("resource","") and option.get("site","")==previous.get("site",""):
			if retained.is_empty() or float(option.utility)>float(retained.utility): retained = option
	if not retained.is_empty() and float(best.utility)-float(retained.utility)<SWITCH_MARGIN: return retained
	return best

static func choose(actor: Dictionary,threat: Vector2,allies: int,supplies: Supplies,assignment: Dictionary,hour: float,previous: Dictionary,trade: Dictionary = {}) -> Dictionary:
	var p: Vector2 = actor.position
	# Safety override preserves live combat semantics until AI07.
	if threat.is_finite() and p.distance_squared_to(threat)<81.0:
		return Legacy.choose(actor,threat,allies,supplies,assignment,hour)
	var options: Array[Dictionary] = []
	var home: Vector2 = assignment.get("home",actor.home)
	var job: String = assignment.get("job",actor.role)
	var night: bool = hour>=20.0 or hour<6.0
	var guard_shift: bool = job=="guard" and night
	var fatigue: float = clampf(float(actor.fatigue)/100.0,0.0,1.0)
	var hunger: float = clampf(float(actor.hunger)/100.0,0.0,1.0)
	var thirst: float = clampf(float(actor.thirst)/100.0,0.0,1.0)
	var hp: float = clampf(float(actor.hp)/100.0,0.0,1.0)
	var courage: float = clampf(float(actor.courage),0.0,1.0)
	var rest_score: float = fatigue*fatigue*0.90+(1.0-hp)*0.20
	if night and not guard_shift: rest_score += 0.27
	if guard_shift and fatigue<0.85: rest_score -= 0.15
	if actor.task=="rest" and fatigue>0.20: rest_score += 0.12
	offer(options,{"task":"rest","goal":home},rest_score)
	# Routine action preserves existing guard shifts and assigned locations.
	var routine: Dictionary
	if assignment.is_empty():
		if actor.task=="patrol" and p.distance_squared_to(actor.goal)>0.49:
			routine = {"task":"patrol","goal":actor.goal}
		else:
			var angle: float = float(posmod(hash([actor.id,int(actor.clock/4.0)]),360))*PI/180.0
			routine = {"task":"patrol","goal":home+Vector2.from_angle(angle)*6.0}
	elif job=="guard":
		var bounds: Rect2 = assignment.bounds.grow(1.5)
		var corners: Array[Vector2] = [bounds.position,Vector2(bounds.end.x,bounds.position.y),bounds.end,Vector2(bounds.position.x,bounds.end.y)]
		routine = {"task":"patrol","goal":corners[posmod(hash(actor.id)+floori(float(actor.clock)/12.0),4)]}
	else:
		routine = {"task":"patrol","goal":home}
	var duty: float = 0.26+0.10*courage+(0.13 if job=="guard" else 0.0)
	if night and not guard_shift: duty -= 0.12
	offer(options,routine,duty)
	for resource in ["food","water"]:
		var need: float = hunger if resource=="food" else thirst
		var stock: int = int(actor[resource])
		var reserve: bool = job=="scavenger" and int(actor.food)+int(actor.water)<3 and stock<2
		if stock>0 and not reserve: continue
		var site: String = supplies.nearest(p,resource)
		if site=="": continue
		var goal: Vector2 = supplies.active[site].position
		var travel_penalty: float = minf(0.20,p.distance_to(goal)*0.004)
		var score: float = (0.22 if stock==0 else 0.12)+need*need*0.80+(0.12 if reserve else 0.0)-travel_penalty
		if stock==0 and need>=0.85: score += 0.20
		offer(options,{"task":"scavenge","goal":goal,"resource":resource,"site":site},score)
	if not trade.is_empty() and assignment.is_empty():
		var deficit: float = thirst if actor.water==0 else hunger
		offer(options,trade,0.25+deficit*0.60-minf(0.16,p.distance_to(trade.goal)*0.012))
	# Critical exhaustion takes precedence except for live danger above.
	if fatigue>=0.90: return {"task":"rest","goal":home,"utility":1.0}
	return select(options,previous)
