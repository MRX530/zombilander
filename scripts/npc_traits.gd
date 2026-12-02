extends RefCounted
const PROFILES = [
	{"courage":78.0,"loyalty":82.0,"skill":1.12,"temperament":"Protector"},
	{"courage":58.0,"loyalty":72.0,"skill":1.08,"temperament":"Prudente"},
	{"courage":65.0,"loyalty":67.0,"skill":1.16,"temperament":"Explorador"},
	{"courage":48.0,"loyalty":85.0,"skill":1.10,"temperament":"Solidario"}
]
static func profile(role: int) -> Dictionary:
	return PROFILES[clampi(role,0,3)].duplicate()

static func retreat_threshold(traits: Dictionary,morale: float) -> float:
	return clampf(42.0-float(traits.courage)*0.16+(50.0-morale)*0.22,20.0,55.0)

static func danger_score(p: Vector3,enemies: Array) -> float:
	var score = 0.0
	for e in enemies:
		var distance = p.distance_to(e["node"].position)
		if distance<7.0:
			score += (1.0-distance/7.0)*(2.0 if e["kind"]==3 else 1.0)
	return score

static func valid(data) -> bool:
	if not data is Dictionary:
		return false
	for key in ["loyalty","experience","fatigue"]:
		var value = data.get(key)
		if not (value is int or value is float) or not is_finite(float(value)) or value<0.0 or value>100.0:
			return false
	return true
