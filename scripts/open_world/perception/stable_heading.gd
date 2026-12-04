extends RefCounted
## Reject one-tick heading reversals without slowing genuine turns.
var heading: Vector2 = Vector2.DOWN
var pending: Vector2 = Vector2.ZERO
var elapsed: float = 0.0

func reset(direction: Vector2) -> float:
	heading = direction.normalized() if direction.length_squared()>0.001 else Vector2.DOWN
	pending = Vector2.ZERO
	elapsed = 0.0
	return yaw()

func observe(direction: Vector2,delta: float,committed: bool) -> float:
	if direction.length_squared()<0.001: return yaw()
	direction = direction.normalized()
	if committed or heading.dot(direction)>=0.0:
		return reset(direction)
	if pending.dot(direction)<0.90:
		pending = direction
		elapsed = 0.0
	elapsed += maxf(delta,0.0)
	if elapsed>=0.20: return reset(direction)
	return yaw()

func yaw() -> float:
	return atan2(-heading.x,-heading.y)
