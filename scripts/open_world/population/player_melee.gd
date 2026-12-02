extends RefCounted
## One contact per committed swing. Gameplay clock, independent of animation FPS.
const WINDUP: float = 0.30
const RECOVERY: float = 0.38
const DURATION: float = WINDUP+RECOVERY
var elapsed: float = DURATION
var direction: Vector2 = Vector2.DOWN
var damage: float = 30.0
var contacted: bool = false

func active() -> bool:
	return elapsed<DURATION

func begin(aim: Vector2,amount: float) -> bool:
	if active() or not aim.is_finite() or aim.length_squared()<0.001: return false
	elapsed = 0.0
	direction = aim.normalized()
	damage = amount
	contacted = false
	return true

func advance(delta: float) -> bool:
	if not active(): return false
	elapsed = minf(DURATION,elapsed+maxf(0.0,delta))
	if not contacted and elapsed>=WINDUP:
		contacted = true
		return true
	return false

func cancel() -> void:
	elapsed = DURATION
	contacted = true
