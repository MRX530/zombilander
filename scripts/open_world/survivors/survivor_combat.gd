extends RefCounted
## Unarmed NPC combat: a single impact, not damage per animation frame.
const WINDUP: float = 0.32
const COOLDOWN: float = 1.45
const REACH: float = 1.55
static func zombie_damage(skill: float) -> float:
	return 10.0+clampf(skill,0.0,1.0)*6.0
static func human_damage(skill: float) -> float:
	return 9.0+clampf(skill,0.0,1.0)*5.0
