extends RefCounted
## Deterministic round-robin planning budget; urgent decisions bypass the queue.
## Simulation time rather than wall time keeps save/replay behavior predictable.
const PERIOD: float = 0.5
const TACTICAL_PERIOD: float = 0.15
var tactical_state: Dictionary = {}
var tactical_due: Dictionary = {}
var clock: float = 0.0
var next_due: Dictionary = {}
var plans: Dictionary = {}
var pending: Dictionary = {}
var slots: Dictionary = {}
var used: int = 0
var limit: int = 1
var evaluated: int = 0
var reused: int = 0
var urgent: int = 0
var deferred: int = 0

func begin(ids: Array,dt: float) -> void:
	clock += dt
	used = 0
	evaluated = 0
	reused = 0
	urgent = 0
	deferred = 0
	var present: Dictionary = {}
	for id in ids: present[id] = true
	for id in plans.keys():
		if not present.has(id): remove(id)
	limit = maxi(1,ceili(float(ids.size())*dt/PERIOD))
	# Oldest due first. New actors get an immediate first plan separately.
	var due: Array[String] = []
	for id in ids:
		if plans.has(id) and clock>=float(next_due.get(id,0.0)):
			due.append(id)
	due.sort_custom(func(a: String,b: String) -> bool:
		var x: float = float(next_due.get(a,0.0))
		var y: float = float(next_due.get(b,0.0))
		return a<b if x==y else x<y)
	slots.clear()
	for i in range(mini(limit,due.size())): slots[due[i]] = true

func remove(id: String) -> void:
	plans.erase(id)
	next_due.erase(id)
	pending.erase(id)
	slots.erase(id)
	tactical_state.erase(id)
	tactical_due.erase(id)

func should_plan(id: String,immediate: bool) -> bool:
	if immediate or not plans.has(id):
		urgent += 1
		return true
	if slots.has(id) and used<limit:
		used += 1
		return true
	if clock>=float(next_due.get(id,0.0)): deferred += 1
	reused += 1
	return false

## New threats and safety transitions bypass the budget immediately. Stable
## tactical situations reuse the previous choice briefly, never the hit check.
func should_plan_tactical(id: String,critical: bool,situation: String) -> bool:
	var changed: bool = str(tactical_state.get(id,""))!=situation
	if situation.is_empty():
		tactical_state.erase(id)
		tactical_due.erase(id)
		return should_plan(id,critical or changed)
	if critical or changed or not plans.has(id) or clock>=float(tactical_due.get(id,0.0)):
		tactical_state[id] = situation
		tactical_due[id] = clock+TACTICAL_PERIOD
		urgent += 1
		return true
	reused += 1
	return false

func remember(id: String,decision: Dictionary) -> void:
	plans[id] = decision.duplicate()
	# Spread normal refresh deadlines by a stable per-actor phase.
	next_due[id] = clock+PERIOD+float(posmod(hash(id),5))*0.02
	evaluated += 1

func invalidate(id: String) -> void:
	next_due[id] = clock

func stats() -> Dictionary:
	return {"evaluated":evaluated,"reused":reused,"urgent":urgent,"deferred":deferred,"normal_budget":limit,"normal_used":used}
