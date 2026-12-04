extends RefCounted
## Human perception: close awareness, forward vision and bounded last-seen memory.
const RANGE: float = 9.0
const MEMORY: float = 3.0
var remembered: Dictionary = {}

static func sees(p: Vector2,target: Vector2,facing: Vector2,line: Callable) -> bool:
	var offset: Vector2 = target-p
	var d: float = offset.length_squared()
	if d>=RANGE*RANGE: return false
	if d>9.0 and facing.length_squared()>0.001 and facing.normalized().dot(offset.normalized())< -0.15: return false
	return not line.is_valid() or bool(line.call(p,target))

func observe(id: String,visible: Dictionary,dt: float) -> Dictionary:
	if not visible.is_empty():
		remembered[id] = {"position":visible.position,"remaining":MEMORY}
		return visible
	if not remembered.has(id): return {}
	var memory: Dictionary = remembered[id]
	memory.remaining = float(memory.remaining)-dt
	if memory.remaining<=0.0:
		remembered.erase(id)
		return {}
	return {"position":memory.position,"remembered":true}

func remove(id: String) -> void:
	remembered.erase(id)

func prune(active: Dictionary) -> void:
	for id in remembered.keys():
		if not active.has(id): remove(id)
