extends RefCounted
const SIGHT_RANGE: float = 14.0
static func sees(origin: Vector2,target: Vector2,facing: Vector2,line_clear: Callable) -> bool:
	var offset: Vector2 = target-origin
	if offset.length_squared()>SIGHT_RANGE*SIGHT_RANGE: return false
	if offset.length()>3.0 and facing.length_squared()>0.001 and facing.normalized().dot(offset.normalized())<0.15: return false
	return bool(line_clear.call(origin,target))

static func stimulus(actor: Dictionary,noise: Dictionary,context: Dictionary) -> Dictionary:
	var p: Vector2 = actor.position
	var target: Vector2 = context.get("target",Vector2.INF)
	var sight: Callable = context.get("line_clear",Callable())
	if target.is_finite() and sight.is_valid() and sees(p,target,actor.get("facing",Vector2.ZERO),sight):
		return {"position":target,"memory":6.0,"mode":"chase"}
	if not noise.is_empty(): return {"position":noise.position,"memory":5.0,"mode":"investigate"}
	return {}

# Choose the nearest visible human. An already prepared attack retains its victim
# when still present, so switching targets cannot transfer a hit.
static func select_target(actor: Dictionary,context: Dictionary) -> Dictionary:
	var p: Vector2 = actor.position
	var line: Callable = context.get("line_clear",Callable())
	var candidates: Array = context.get("humans",[])
	var player: Vector2 = context.get("target",Vector2.INF)
	var selected: Dictionary = {}
	var best: float = INF
	var retained: Dictionary = {}
	var retained_distance: float = INF
	for i in range(candidates.size()+1):
		if i==candidates.size() and not player.is_finite(): continue
		var candidate: Dictionary = candidates[i] if i<candidates.size() else {"id":"player","position":player}
		var target: Vector2 = candidate.position
		if float(actor.get("windup",0.0))>0.0:
			if candidate.id==actor.get("attack_target","player"): return candidate
			continue
		var distance: float = p.distance_squared_to(target)
		if distance>SIGHT_RANGE*SIGHT_RANGE: continue
		var preferred: bool = candidate.id==actor.get("chase_id","")
		if not preferred and distance>=best: continue
		if not line.is_valid() or not sees(p,target,actor.get("facing",Vector2.ZERO),line): continue
		if preferred:
			retained = candidate
			retained_distance = distance
		if distance<best:
			selected = candidate
			best = distance
	if not retained.is_empty() and retained_distance<=best*1.75+2.25: return retained
	return selected
