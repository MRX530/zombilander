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
