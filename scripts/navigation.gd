extends RefCounted
# Lightweight visibility graph for the current house and workbench layout.
const Arena = preload("res://scripts/arena.gd")
const HOUSE_HALF = Vector2(3.22,2.72)
const BENCH_HALF = Vector2(1.15,0.70)

static func inside(p: Vector3, center: Vector3, half: Vector2) -> bool:
	return absf(p.x-center.x)<half.x and absf(p.z-center.z)<half.y

static func segment_hits(a: Vector3, b: Vector3, center: Vector3, half: Vector2) -> bool:
	var start = Vector2(a.x-center.x,a.z-center.z)
	var delta = Vector2(b.x-a.x,b.z-a.z)
	var lo = 0.0
	var hi = 1.0
	for axis in range(2):
		if absf(delta[axis])<0.00001:
			if absf(start[axis])>=half[axis]:
				return false
			continue
		var t1 = (-half[axis]-start[axis])/delta[axis]
		var t2 = (half[axis]-start[axis])/delta[axis]
		lo = maxf(lo,minf(t1,t2))
		hi = minf(hi,maxf(t1,t2))
		if lo>=hi:
			return false
	return hi>0.0 and lo<1.0

static func blocked(a: Vector3,b: Vector3,extra: Array = []) -> bool:
	if segment_hits(a,b,Arena.HOUSE,HOUSE_HALF) or segment_hits(a,b,Arena.BENCH,BENCH_HALF): return true
	for rect in extra:
		if segment_hits(a,b,rect[0],rect[1]): return true
	return false

static func free_point(p: Vector3,extra: Array = []) -> Vector3:
	var result = Vector3(clampf(p.x,-Arena.LIMIT,Arena.LIMIT),0,clampf(p.z,-Arena.LIMIT,Arena.LIMIT))
	for rect in [[Arena.HOUSE,HOUSE_HALF],[Arena.BENCH,BENCH_HALF]]+extra:
		var center: Vector3 = rect[0]
		var half: Vector2 = rect[1]
		if not inside(result,center,half):
			continue
		var dx = result.x-center.x
		var dz = result.z-center.z
		if half.x-absf(dx)<half.y-absf(dz):
			result.x = center.x+(1.0 if dx>=0 else -1.0)*(half.x+0.16)
		else:
			result.z = center.z+(1.0 if dz>=0 else -1.0)*(half.y+0.16)
	return result

static func corners(extra: Array = []) -> Array[Vector3]:
	var points: Array[Vector3] = []
	for rect in [[Arena.HOUSE,HOUSE_HALF],[Arena.BENCH,BENCH_HALF]]+extra:
		var center: Vector3 = rect[0]
		var half: Vector2 = rect[1]
		for sx in [-1.0,1.0]:
			for sz in [-1.0,1.0]:
				points.append(center+Vector3(sx*(half.x+0.32),0,sz*(half.y+0.32)))
	return points

static func waypoint(origin: Vector3, destination: Vector3,extra: Array = []) -> Vector3:
	var start = free_point(origin,extra)
	var goal = free_point(destination,extra)
	if start.distance_squared_to(origin)>0.06:
		return start
	if not blocked(start,goal,extra):
		return goal
	var points: Array[Vector3] = [start,goal]
	points.append_array(corners(extra))
	var distance: Array[float] = []
	var previous: Array[int] = []
	var visited: Array[bool] = []
	for i in range(points.size()):
		distance.append(INF)
		previous.append(-1)
		visited.append(false)
	distance[0] = 0.0
	for i in range(points.size()):
		var current = -1
		var lowest = INF
		for j in range(points.size()):
			if not visited[j] and distance[j]<lowest:
				current = j
				lowest = distance[j]
		if current<0 or current==1:
			break
		visited[current] = true
		for j in range(points.size()):
			if j==current or visited[j] or blocked(points[current],points[j],extra):
				continue
			var cost = distance[current]+points[current].distance_to(points[j])
			if cost<distance[j]:
				distance[j] = cost
				previous[j] = current
	if previous[1]<0:
		return start
	var next = 1
	while previous[next]>0:
		next = previous[next]
	return points[next]
