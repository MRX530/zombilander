extends RefCounted
## Distance a moving footprint can travel before an unpresented cell.
const Grid = preload("res://scripts/open_world/core/chunk_coordinates.gd")

static func distance(loaded: Dictionary,start: Vector2,direction: Vector2,reach: float,half: Vector2,bounds: Rect2i = Rect2i()) -> float:
	var end := start+direction*reach
	var first := Grid.cell_at(start.min(end)-half)
	var last := Grid.cell_at(start.max(end)+half)
	var clear := reach
	for x in range(first.x,last.x+1):
		for y in range(first.y,last.y+1):
			var cell := Vector2i(x,y)
			if loaded.has(cell) or (bounds.has_area() and not bounds.has_point(cell)): continue
			var low := Vector2(cell)*Grid.CHUNK_SIZE-half
			var high := Vector2(cell+Vector2i.ONE)*Grid.CHUNK_SIZE+half
			var enter := 0.0
			var leave := clear
			for axis in range(2):
				if is_zero_approx(direction[axis]):
					if start[axis]<=low[axis] or start[axis]>=high[axis]:
						leave = -1.0
						break
				else:
					var a := (low[axis]-start[axis])/direction[axis]
					var b := (high[axis]-start[axis])/direction[axis]
					enter = maxf(enter,minf(a,b))
					leave = minf(leave,maxf(a,b))
			if enter<leave: clear = enter
	return clear
