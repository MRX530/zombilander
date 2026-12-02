extends RefCounted
## Bounded tactical assessment of visible local enemies.
static func strength(actor: Dictionary) -> float:
	return (0.35+0.65*clampf(float(actor.hp)/100.0,0.0,1.0))*(1.0-0.55*clampf(float(actor.fatigue)/100.0,0.0,1.0))*(0.7+0.6*clampf(float(actor.skill),0.0,1.0))

static func choose(actor: Dictionary,threat: Vector2,enemies: Array[Vector2],support: float,line: Callable,available: Callable) -> Dictionary:
	var p: Vector2 = actor.position
	var courage: float = clampf(float(actor.courage),0.0,1.0)
	var power: float = strength(actor)+support*0.65
	var opposition: float = maxf(1.0,float(enemies.size()))*0.85
	var threshold: float = 1.25-0.55*courage
	if actor.task=="flee": threshold += 0.15
	if float(actor.hp)>35.0 and float(actor.fatigue)<85.0 and courage>=0.22 and power>=opposition*threshold:
		return {"task":"fight","goal":threat}
	var away: Vector2 = (p-threat).normalized()
	if away.length_squared()<0.001: away = Vector2.RIGHT
	var candidates: Array[Vector2] = [p+away*6.0,p+away.rotated(0.65)*6.0,p+away.rotated(-0.65)*6.0,p+away.rotated(1.25)*6.0,p+away.rotated(-1.25)*6.0]
	var best: Vector2 = p
	var best_score: float = -INF
	for goal in candidates:
		if available.is_valid() and not bool(available.call(goal)): continue
		if line.is_valid() and not bool(line.call(p,goal)): continue
		var safety: float = goal.distance_to(threat)
		for other in enemies: safety = minf(safety,goal.distance_to(other))
		var score: float = safety+away.dot((goal-p).normalized())*1.4
		if score>best_score:
			best_score = score
			best = goal
	if best==p: best = p+away*3.0
	return {"task":"flee","goal":best}
