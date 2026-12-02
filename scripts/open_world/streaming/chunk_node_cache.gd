extends RefCounted
## Bounded LRU pool of detached static chunk trees; excludes actors and loot.
var capacity: int
var entries: Dictionary = {}
var order: Array[Vector2i] = []
var hits: int = 0
var evictions: int = 0

func _init(max_entries: int = 8) -> void:
	capacity = maxi(0,max_entries)

func store(cell: Vector2i,node: Node3D) -> void:
	assert(node.get_parent()==null)
	if entries.has(cell):
		entries[cell].free()
		order.erase(cell)
	entries[cell] = node
	order.append(cell)
	trim(capacity)

func trim(limit: int) -> void:
	while order.size()>maxi(0,limit):
		var oldest: Vector2i = order.pop_front()
		var expired: Node3D = entries[oldest]
		entries.erase(oldest)
		expired.free()
		evictions += 1

func take(cell: Vector2i) -> Node3D:
	if not entries.has(cell): return null
	var node: Node3D = entries[cell]
	entries.erase(cell)
	order.erase(cell)
	hits += 1
	return node

func clear() -> void:
	for node in entries.values():
		if is_instance_valid(node): node.free()
	entries.clear()
	order.clear()
