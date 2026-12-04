extends RefCounted
## Noise events are independent from enemy spawning or presentation.
const MAX_SOUNDS: int = 32
var sounds: Array[Dictionary] = []
const PLAYER_NOISE := {
	"step":Vector2(6,0.9), "run":Vector2(13,1.25), "inside":Vector2(3,0.85),
	"engine_idle":Vector2(10,1.25), "engine":Vector2(23,1.5), "horn":Vector2(52,2.7),
	"melee":Vector2(21,2.1), "door":Vector2(9,1.1), "door_force":Vector2(39,2.8),
	"inside_loot":Vector2(4,1.0), "loot":Vector2(6,0.9), "build":Vector2(14,1.6)
}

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
	append_event({"position":position,"radius":reach,"remaining":3.0})
	return reach

func report_player(position: Vector2,kind: String) -> void:
	if not PLAYER_NOISE.has(kind): return
	var profile: Vector2 = PLAYER_NOISE[kind]
	append_event({"position":position,"radius":profile.x,"remaining":profile.y,
		"duration":profile.y,"player_kind":kind})

func append_event(event: Dictionary) -> void:
	if sounds.size()>=MAX_SOUNDS: sounds.pop_front()
	sounds.append(event)

static func effective_radius(event: Dictionary) -> float:
	var radius: float = event.radius
	if not event.has("player_kind"): return radius
	return radius*clampf(float(event.remaining)/float(event.duration),0.0,1.0)

func player_signal() -> Dictionary:
	var loudest: Dictionary = {}
	var reach := 0.0
	for event in sounds:
		if not event.has("player_kind"): continue
		var radius := effective_radius(event)
		if radius>=reach:
			reach = radius
			loudest = {"kind":event.player_kind,"radius":radius}
	return loudest

func audible_at(position: Vector2) -> bool:
	for event in sounds:
		var reach := effective_radius(event)
		if position.distance_squared_to(event.position)<reach*reach: return true
	return false

func strongest_at(position: Vector2,line: Callable = Callable()) -> Dictionary:
	var best: float = 0.0
	var selected: Dictionary = {}
	for event in sounds:
		var distance: float = position.distance_to(event.position)
		var score := effective_radius(event)-distance
		if not event.has("player_kind"): score *= float(event.remaining)/3.0
		if score>best and line.is_valid() and not line.call(position,event.position):
			# Walls muffle quiet movement more than loud activity. No omniscient
			# target assignment: the listener investigates only the sound source.
			var quiet: bool = event.get("player_kind","") in ["step","inside","loot","inside_loot","run"]
			score -= effective_radius(event)*(0.50 if quiet else 0.18)
		if score>best:
			best = score
			selected = event
	return selected

func advance(dt: float) -> void:
	for i in range(sounds.size()-1,-1,-1):
		sounds[i].remaining -= dt
		if sounds[i].remaining<=0.0: sounds.remove_at(i)
