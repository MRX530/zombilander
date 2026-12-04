extends RefCounted
const CAPACITY: int = 64
var events: Array[Dictionary] = []
var total: int = 0
func record(tick: int,kind: String,cell: Vector2i,details: Dictionary = {}) -> void:
	total += 1
	if events.size()>=CAPACITY: events.pop_front()
	events.append({"sequence":total,"tick":tick,"kind":kind,"cell":cell,"details":details.duplicate(true)})
