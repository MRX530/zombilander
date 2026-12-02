extends RefCounted
## Mutable broad phase. Queries preserve original insertion order and exact radius.
const SIZE: float = 8.0
var buckets: Dictionary = {}
var cells: Dictionary = {}
var positions: Dictionary = {}
var order: Dictionary = {}
var next_order: int = 0

func cell_at(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x/SIZE),floori(p.y/SIZE))

func clear() -> void:
	buckets.clear()
	cells.clear()
	positions.clear()
	order.clear()
	next_order = 0

func put(id: String,p: Vector2) -> void:
	var cell: Vector2i = cell_at(p)
	if not order.has(id):
		order[id] = next_order
		next_order += 1
	if cells.has(id) and cells[id]!=cell:
		var previous: Vector2i = cells[id]
		buckets[previous].erase(id)
		if buckets[previous].is_empty(): buckets.erase(previous)
	if not buckets.has(cell): buckets[cell] = {}
	buckets[cell][id] = true
	cells[id] = cell
	positions[id] = p

func remove(id: String) -> void:
	if not cells.has(id): return
	var cell: Vector2i = cells[id]
	buckets[cell].erase(id)
	if buckets[cell].is_empty(): buckets.erase(cell)
	cells.erase(id)
	positions.erase(id)
	order.erase(id)

func rebuild(actors: Dictionary) -> void:
	clear()
	for id in actors: put(str(id),actors[id].position)

func query(p: Vector2,radius: float) -> Array[String]:
	var result: Array[String] = []
	var lo: Vector2i = cell_at(p-Vector2.ONE*radius)
	var hi: Vector2i = cell_at(p+Vector2.ONE*radius)
	var limit: float = radius*radius
	for x in range(lo.x,hi.x+1):
		for y in range(lo.y,hi.y+1):
			for id in buckets.get(Vector2i(x,y),{}):
				if p.distance_squared_to(positions[id])<=limit: result.append(id)
	result.sort_custom(func(a: String,b: String) -> bool: return int(order[a])<int(order[b]))
	return result
