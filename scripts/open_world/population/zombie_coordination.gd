extends RefCounted
## Per-tick local crowd coordination. No persistent state or extra path searches.
const Index = preload("res://scripts/open_world/perception/entity_index.gd")
const SPACING: float = 0.68
const MAX_WINDUPS: int = 2
const MAX_SLOT_CHECKS: int = 24
var index := Index.new()
var windups: Dictionary = {}
var slots: Dictionary = {}
var slot_checks: Dictionary = {}
var grouped: Dictionary = {}
var candidates_checked: int = 0

func register(id: String,actor: Dictionary) -> void:
	index.put(id,actor.position)
	if float(actor.get("windup",0.0))>0.0:
		started(str(actor.get("attack_target","player")))

func allowed(victim: String) -> bool:
	return int(windups.get(victim,0))<MAX_WINDUPS

func started(victim: String) -> void:
	windups[victim] = int(windups.get(victim,0))+1

# Claim an approach direction rather than a point occupied by another actor.
# Eight near slots and eight outer slots; only used near a visible victim.
func approach(id: String,p: Vector2,target: Vector2,victim: String,can_attack: bool,line: Callable) -> Vector2:
	if not line.is_valid() or p.distance_squared_to(target)>25.0: return target
	if not grouped.has(victim): grouped[victim] = index.query(target,5.0).size()>=2
	if not grouped[victim]: return target
	if not slots.has(victim): slots[victim] = {}
	var reserved: Dictionary = slots[victim]
	var radius: float = 1.22 if can_attack else 2.05
	var ring: int = 0 if can_attack else 8
	var nearest: int = posmod(roundi((p-target).angle()/TAU*8.0),8)
	for offset in [0,1,-1,2,-2,3,-3,4]:
		var slot: int = posmod(nearest+offset,8)+ring
		if reserved.has(slot): continue
		if int(slot_checks.get(victim,0))>=MAX_SLOT_CHECKS: break
		slot_checks[victim] = int(slot_checks.get(victim,0))+1
		var goal: Vector2 = target+Vector2.from_angle(float(slot%8)*TAU/8.0)*radius
		if not line.call(p,goal) or not line.call(goal,target): continue
		if not free_step(id,p,goal,index.query(goal,SPACING)): continue
		reserved[slot] = id
		return goal
	return p if not can_attack and p.distance_squared_to(target)<4.0 else target

func free_step(id: String,p: Vector2,next: Vector2,neighbors: Array[String]) -> bool:
	for other in neighbors:
		if other==id: continue
		var at: Vector2 = index.positions[other]
		var before: float = p.distance_squared_to(at)
		var after: float = next.distance_squared_to(at)
		if after<SPACING*SPACING and after<=before+0.00001: return false
	return true

# Try at most four short sidesteps, never bypass the physical route check.
func separate(id: String,p: Vector2,next: Vector2,line: Callable) -> Vector2:
	var move: Vector2 = next-p
	if move.length_squared()<0.000001 or not line.is_valid(): return next
	var neighbors: Array[String] = index.query(p,SPACING+move.length())
	if neighbors.size()<=1 or free_step(id,p,next,neighbors): return next
	# Stable left/right preference avoids alternating sides every frame.
	var side: float = 1.0 if posmod(hash(id),2)==0 else -1.0
	for angle in [PI*0.25,-PI*0.25,PI*0.5,-PI*0.5]:
		candidates_checked += 1
		var candidate: Vector2 = p+move.rotated(angle*side)
		if free_step(id,p,candidate,neighbors) and line.call(p,candidate): return candidate
	return p
