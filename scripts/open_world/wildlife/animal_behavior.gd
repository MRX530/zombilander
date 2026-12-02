extends RefCounted
## Species-specific local behavior. No new resources or global simulation.
const PROFILES = {
	"dog":{"sight":10.0,"personal":2.0,"walk":1.25,"run":3.8,"roam":7.0,"memory":3.0},
	"chicken":{"sight":6.0,"personal":4.0,"walk":0.95,"run":2.8,"roam":3.5,"memory":2.0},
	"pig":{"sight":7.0,"personal":3.0,"walk":0.65,"run":2.5,"roam":5.0,"memory":4.0}
}
static func profile(kind: String) -> Dictionary:
	return PROFILES.get(kind,PROFILES["pig"])

static func perceive(p: Vector2,target: Vector2,radius: float,line: Callable) -> bool:
	var d: float = p.distance_squared_to(target)
	return d<radius*radius and (d<2.25 or not line.is_valid() or bool(line.call(p,target)))

static func choose_escape(p: Vector2,threat: Vector2,home: Vector2,valid: Callable,line: Callable) -> Vector2:
	var away: Vector2 = (p-threat).normalized()
	if away==Vector2.ZERO: away = Vector2.RIGHT
	var best: Vector2 = p
	var best_score: float = -INF
	for angle in [0.0,0.7,-0.7,1.4,-1.4,2.1,-2.1]:
		var goal: Vector2 = p+away.rotated(angle)*4.5
		if valid.is_valid() and not bool(valid.call(goal)): continue
		if line.is_valid() and not bool(line.call(p,goal)): continue
		var score: float = goal.distance_to(threat)-0.08*goal.distance_to(home)
		if score>best_score:
			best_score = score
			best = goal
	return best

static func routine(kind: String,id: String,home: Vector2,tick: int,hour: float) -> Dictionary:
	var rng = RandomNumberGenerator.new()
	rng.seed = hash([id,tick,0x9a21])
	var night: bool = hour>=20.0 or hour<6.0
	var roll: float = rng.randf()
	var state: String = "walk"
	if kind=="chicken":
		state = "idle" if night else ("feed" if roll<0.65 else "walk")
	elif kind=="pig":
		state = "idle" if roll<0.25 else ("feed" if roll<0.70 else "walk")
	else:
		state = "idle" if roll<0.25 else ("feed" if roll<0.35 else "walk")
	var goal: Vector2 = home+Vector2.from_angle(rng.randf_range(0,TAU))*rng.randf_range(1.0,float(profile(kind).roam))
	return {"state":state,"goal":goal,"clock":rng.randf_range(2.5,6.5)}

static func speed(kind: String,state: String) -> float:
	var data: Dictionary = profile(kind)
	return float(data.run if state=="flee" else data.walk)
