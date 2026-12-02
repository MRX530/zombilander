extends RefCounted
## Noise events are independent from enemy spawning or presentation.
const MAX_SOUNDS: int = 32
var sounds: Array[Dictionary] = []

# Game adapters should report actual nearby people, fights and shots, not
# synthesize enemies from noise. People count increases audibility sublinearly.
static func hearing_radius(people: int,fighting: bool,shots: int = 0) -> float:
	if people<=0 and shots<=0: return 0.0
	var crowd: float = sqrt(float(clampi(people,0,64)))
	var reach: float = 3.0+3.0*crowd if people>0 else 0.0
	if fighting and people>0: reach += 12.0+3.0*crowd
	if shots>0: reach += 35.0+8.0*sqrt(float(clampi(shots,0,16)))
	return minf(96.0,reach)

func report_activity(position: Vector2,people: int,fighting: bool,shots: int = 0) -> float:
	var reach: float = hearing_radius(people,fighting,shots)
	if reach<=0.0: return reach
	if sounds.size()>=MAX_SOUNDS: sounds.pop_front()
	sounds.append({"position":position,"radius":reach,"remaining":3.0})
	return reach

func strongest_at(position: Vector2) -> Dictionary:
	var best: float = 0.0
	var selected: Dictionary = {}
	for event in sounds:
		var distance: float = position.distance_to(event.position)
		var score: float = (float(event.radius)-distance)*float(event.remaining)/3.0
		if score>best:
			best = score
			selected = event
	return selected

func advance(dt: float) -> void:
	for i in range(sounds.size()-1,-1,-1):
		sounds[i].remaining -= dt
		if sounds[i].remaining<=0.0: sounds.remove_at(i)
