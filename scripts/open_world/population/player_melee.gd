extends RefCounted
## One contact per committed swing. Gameplay clock, independent of animation FPS.
const WINDUP: float = 0.30
const RECOVERY: float = 0.38
const DURATION: float = WINDUP+RECOVERY
var elapsed: float = DURATION
var direction: Vector2 = Vector2.DOWN
var damage: float = 30.0
var reach: float = 2.0
var windup: float = WINDUP
var duration: float = DURATION
var style: int = 0
var contacted: bool = false

func active() -> bool:
	return elapsed<duration

func begin(aim: Vector2,amount: float,profile: Dictionary = {}) -> bool:
	if active() or not aim.is_finite() or aim.length_squared()<0.001: return false
	elapsed = 0.0
	direction = aim.normalized()
	damage = amount
	reach = float(profile.get("reach",2.0))
	windup = float(profile.get("windup",WINDUP))
	duration = windup+float(profile.get("recovery",RECOVERY))
	style = int(profile.get("style",0))
	contacted = false
	return true

func advance(delta: float) -> bool:
	if not active(): return false
	elapsed = minf(duration,elapsed+maxf(0.0,delta))
	if not contacted and elapsed>=windup:
		contacted = true
		return true
	return false

func cancel() -> void:
	elapsed = duration
	contacted = true
