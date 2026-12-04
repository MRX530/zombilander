extends RefCounted
## Integer cell origin; physical scene positions stay local to it.
const Grid = preload("res://scripts/open_world/core/chunk_coordinates.gd")
const THRESHOLD: float = 256.0
var origin_cell: Vector2i = Vector2i.ZERO
var shifts: int = 0

func offset() -> Vector2:
	return Vector2(origin_cell)*Grid.CHUNK_SIZE

func to_world(local: Vector2) -> Vector2:
	return local+offset()

func to_local(world: Vector2) -> Vector2:
	return world-offset()

func chunk_local(cell: Vector2i) -> Vector3:
	var delta: Vector2i = cell-origin_cell
	return Vector3(delta.x*Grid.CHUNK_SIZE,0,delta.y*Grid.CHUNK_SIZE)

func recenter(local: Vector2) -> Vector2:
	if maxf(absf(local.x),absf(local.y))<THRESHOLD: return Vector2.ZERO
	var shift: Vector2i = Grid.cell_at(local)
	origin_cell += shift
	shifts += 1
	return Vector2(shift)*Grid.CHUNK_SIZE
