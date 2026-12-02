extends RefCounted
## Local routing independent of the arena.
var obstacles: Array[Rect2] = []
func blocked_point(p: Vector2) -> bool:
	for rect in obstacles:
		if rect.has_point(p): return true
	return false

func segment_hits(a: Vector2,b: Vector2,rect: Rect2) -> bool:
	# Broad-phase rejection, then allocation-free Liang-Barsky/slab clipping.
	if maxf(a.x,b.x)<rect.position.x or minf(a.x,b.x)>rect.end.x: return false
	if maxf(a.y,b.y)<rect.position.y or minf(a.y,b.y)>rect.end.y: return false
	var d: Vector2 = b-a
	var enter: float = 0.0
	var leave: float = 1.0
	if absf(d.x)>0.000001:
		var ax: float = (rect.position.x-a.x)/d.x
		var bx: float = (rect.end.x-a.x)/d.x
		enter = maxf(enter,minf(ax,bx))
		leave = minf(leave,maxf(ax,bx))
	if absf(d.y)>0.000001:
		var ay: float = (rect.position.y-a.y)/d.y
		var by: float = (rect.end.y-a.y)/d.y
		enter = maxf(enter,minf(ay,by))
		leave = minf(leave,maxf(ay,by))
	return enter<=leave

func clear_line(a: Vector2,b: Vector2) -> bool:
	for rect in obstacles:
		if segment_hits(a,b,rect): return false
	return true

func escape_point(p: Vector2) -> Vector2:
	var best: Vector2 = p
	var distance: float = INF
	for rect in obstacles:
		if not rect.has_point(p): continue
		for candidate in [Vector2(rect.position.x-0.12,p.y),Vector2(rect.end.x+0.12,p.y),Vector2(p.x,rect.position.y-0.12),Vector2(p.x,rect.end.y+0.12)]:
			var point: Vector2 = candidate
			if not blocked_point(point) and p.distance_squared_to(point)<distance:
				best = point
				distance = p.distance_squared_to(point)
	return best

func waypoint(p: Vector2,goal: Vector2,actor: Dictionary) -> Vector2:
	if blocked_point(p): return escape_point(p)
	if clear_line(p,goal):
		actor.erase("detour")
		return goal
	var cached: Vector2 = actor.get("detour",p)
	if p.distance_to(cached)>0.18 and clear_line(p,cached): return cached
	var best: Vector2 = p
	var cost: float = INF
	for rect in obstacles:
		if not segment_hits(p,goal,rect): continue
		var expanded: Rect2 = rect.grow(0.24)
		for candidate in [expanded.position,Vector2(expanded.end.x,expanded.position.y),expanded.end,Vector2(expanded.position.x,expanded.end.y)]:
			var point: Vector2 = candidate
			if p.distance_to(point)<0.18 or not clear_line(p,point): continue
			var score: float = p.distance_to(point)+point.distance_to(goal)
			if score<cost:
				best = point
				cost = score
	actor["detour"] = best
	return best

func advance(p: Vector2,goal: Vector2,actor: Dictionary,amount: float) -> Vector2:
	var next: Vector2 = p.move_toward(waypoint(p,goal,actor),amount)
	if blocked_point(p): return next
	return next if clear_line(p,next) else p
