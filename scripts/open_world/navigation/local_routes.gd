extends RefCounted
## Local routing independent of the arena.
var obstacles: Array[Rect2] = []
const BUCKET_SIZE: float = 8.0
var buckets: Dictionary = {}
var indexed_count: int = -1
var revision: int = 0
var route_cache: Dictionary = {}
var route_clock: int = 0
var route_builds: int = 0
var route_hits: int = 0
var route_failures: int = 0
var blocked_goals: int = 0
var moving_goals: int = 0
var invalidated_entries: int = 0
var planning_budget: int = 0
var advanced_enabled: bool = false
const MAX_CACHE: int = 128
const MAX_POINTS: int = 26
const MAX_SEARCH_OBSTACLES: int = 20
const MAX_BUILDS_PER_TICK: int = 3

func bucket_at(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x/BUCKET_SIZE),floori(p.y/BUCKET_SIZE))

func rebuild_index() -> void:
	buckets.clear()
	revision += 1
	invalidated_entries += route_cache.size()
	route_cache.clear()
	for i in range(obstacles.size()):
		var rect: Rect2 = obstacles[i]
		var first: Vector2i = bucket_at(rect.position)
		var last: Vector2i = bucket_at(rect.end)
		for x in range(first.x,last.x+1):
			for y in range(first.y,last.y+1):
				var key = Vector2i(x,y)
				if not buckets.has(key): buckets[key] = []
				buckets[key].append(i)
	indexed_count = obstacles.size()

func nearby(a: Vector2,b: Vector2) -> Array[Rect2]:
	if indexed_count!=obstacles.size(): rebuild_index()
	var first: Vector2i = bucket_at(a.min(b))
	var last: Vector2i = bucket_at(a.max(b))
	# Long paths must not allocate an unbounded grid query.
	if (last.x-first.x+1)*(last.y-first.y+1)>128: return obstacles
	var result: Array[Rect2] = []
	var seen: Dictionary = {}
	for x in range(first.x,last.x+1):
		for y in range(first.y,last.y+1):
			for index in buckets.get(Vector2i(x,y),[]):
				if seen.has(index): continue
				seen[index] = true
				result.append(obstacles[index])
	return result

func blocked_point(p: Vector2) -> bool:
	if indexed_count!=obstacles.size(): rebuild_index()
	# Single-cell point queries need neither a temporary rectangle array nor
	# a deduplication dictionary. Bucket entries already contain unique IDs.
	for index in buckets.get(bucket_at(p),[]):
		if obstacles[index].has_point(p): return true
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
	if indexed_count!=obstacles.size(): rebuild_index()
	var first: Vector2i = bucket_at(a.min(b))
	var last: Vector2i = bucket_at(a.max(b))
	# Short steering/contact checks dominate the hot path. Avoid constructing
	# candidate arrays. The long-path fallback retains the existing bound.
	if (last.x-first.x+1)*(last.y-first.y+1)>128:
		for rect in obstacles:
			if segment_hits(a,b,rect): return false
		return true
	if first==last:
		for index in buckets.get(first,[]):
			if segment_hits(a,b,obstacles[index]): return false
		return true
	var seen: Dictionary = {}
	for x in range(first.x,last.x+1):
		for y in range(first.y,last.y+1):
			for index in buckets.get(Vector2i(x,y),[]):
				if seen.has(index): continue
				seen[index] = true
				if segment_hits(a,b,obstacles[index]): return false
	return true

func escape_point(p: Vector2) -> Vector2:
	var best: Vector2 = p
	var distance: float = INF
	for rect in nearby(p,p):
		if not rect.has_point(p): continue
		for candidate in [Vector2(rect.position.x-0.12,p.y),Vector2(rect.end.x+0.12,p.y),Vector2(p.x,rect.position.y-0.12),Vector2(p.x,rect.end.y+0.12)]:
			var point: Vector2 = candidate
			if not blocked_point(point) and p.distance_squared_to(point)<distance:
				best = point
				distance = p.distance_squared_to(point)
	return best

## Resolve an impossible destination to a reachable edge rather than circling
## the solid indefinitely. The projection is navigation-only: callers still
## check their actual interaction/attack distance and line of sight.
func approach_point(p: Vector2,goal: Vector2) -> Vector2:
	var best: Vector2 = p
	var score: float = INF
	var fallback: Vector2 = p
	var fallback_cost: float = INF
	for rect in nearby(goal,goal):
		if not rect.has_point(goal): continue
		var edge: Rect2 = rect.grow(0.30)
		for point in [Vector2(edge.position.x,goal.y),Vector2(edge.end.x,goal.y),Vector2(goal.x,edge.position.y),Vector2(goal.x,edge.end.y),edge.position,Vector2(edge.end.x,edge.position.y),edge.end,Vector2(edge.position.x,edge.end.y)]:
			if blocked_point(point): continue
			var cost: float = point.distance_to(goal)*2.0+p.distance_to(point)
			if cost<fallback_cost:
				fallback_cost = cost
				fallback = point
			if not clear_line(p,point): continue
			if cost<score:
				score = cost
				best = point
	return fallback if score==INF else best

func waypoint(p: Vector2,goal: Vector2,actor: Dictionary) -> Vector2:
	if blocked_point(p): return escape_point(p)
	if blocked_point(goal):
		var approach: Vector2 = approach_point(p,goal)
		return waypoint(p,approach,actor) if approach!=p else p
	if clear_line(p,goal):
		actor.erase("detour")
		return goal
	var cached: Vector2 = actor.get("detour",p)
	if p.distance_to(cached)>0.18 and clear_line(p,cached): return cached
	var best: Vector2 = p
	var cost: float = INF
	for rect in nearby(p,goal):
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

func advance(p: Vector2,goal: Vector2,actor: Dictionary,amount: float,route_id: String = "") -> Vector2:
	var target: Vector2 = advanced_waypoint(p,goal,actor,route_id) if advanced_enabled else waypoint(p,goal,actor)
	var next: Vector2 = p.move_toward(target,amount)
	if blocked_point(p): return next
	return next if clear_line(p,next) else p

## Reset a count budget once per simulation tick, not per actor.
func begin_tick() -> void:
	advanced_enabled = true
	planning_budget = MAX_BUILDS_PER_TICK
	route_clock += 1
	for id in route_cache.keys():
		if route_clock-int(route_cache[id].last)>80: route_cache.erase(id)

## Small visibility graph around the local problem. A bounded Dijkstra search
## tests edges lazily; the result is a sequence of verified clear segments.
func build_route(p: Vector2,goal: Vector2) -> Array[Vector2]:
	var empty: Array[Vector2] = []
	if blocked_point(p) or blocked_point(goal): return empty
	if clear_line(p,goal):
		var direct: Array[Vector2] = [goal]
		return direct
	var points: Array[Vector2] = [p,goal]
	var candidates: Array[Rect2] = nearby(p.min(goal)-Vector2.ONE*4.0,p.max(goal)+Vector2.ONE*4.0)
	var ranked: Array[Dictionary] = []
	for rect in candidates:
		var center: Vector2 = rect.get_center()
		var projection: Vector2 = Geometry2D.get_closest_point_to_segment(center,p,goal)
		ranked.append({"rect":rect,"distance":center.distance_squared_to(projection)})
	ranked.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return float(a.distance)<float(b.distance))
	for i in range(mini(ranked.size(),MAX_SEARCH_OBSTACLES)):
		var expanded: Rect2 = ranked[i].rect
		expanded = expanded.grow(0.30)
		for corner in [expanded.position,Vector2(expanded.end.x,expanded.position.y),expanded.end,Vector2(expanded.position.x,expanded.end.y)]:
			if points.size()>=MAX_POINTS: break
			if not blocked_point(corner) and not points.has(corner): points.append(corner)
		if points.size()>=MAX_POINTS: break
	var costs: Array[float] = []
	var parents: Array[int] = []
	var closed: Array[bool] = []
	for i in range(points.size()):
		costs.append(INF)
		parents.append(-1)
		closed.append(false)
	costs[0] = 0.0
	for iteration in range(points.size()):
		var current: int = -1
		var best: float = INF
		for i in range(points.size()):
			if not closed[i] and costs[i]<best:
				best = costs[i]
				current = i
		if current<0: break
		if current==1:
			var result: Array[Vector2] = []
			var at: int = 1
			while at>0:
				result.push_front(points[at])
				at = parents[at]
			return result
		closed[current] = true
		for j in range(1,points.size()):
			if closed[j] or j==current: continue
			var cost: float = best+points[current].distance_to(points[j])
			if cost>=costs[j]: continue
			if not clear_line(points[current],points[j]): continue
			costs[j] = cost
			parents[j] = current
	return empty

func advanced_waypoint(p: Vector2,goal: Vector2,actor: Dictionary,route_id: String = "") -> Vector2:
	# The old local fallback remains valid for actors with no stable identity.
	var id: String = route_id if not route_id.is_empty() else ("human:"+str(actor.id) if actor.has("id") else "")
	if id.is_empty(): return waypoint(p,goal,actor)
	if blocked_point(p):
		route_cache.erase(id)
		return escape_point(p)
	if p.distance_squared_to(goal)<=0.000001: return goal
	if blocked_point(goal):
		blocked_goals += 1
		route_cache.erase(id)
		return waypoint(p,goal,actor)
	var entry: Dictionary = route_cache.get(id,{})
	if not entry.is_empty():
		var cached_path: Array = entry.path
		# A failed local graph should not be rebuilt each time a moving target
		# drifts slightly. Allow an immediate direct route or a materially new
		# start/goal, while retaining the existing short retry interval.
		if cached_path.is_empty() and int(entry.revision)==revision and route_clock<int(entry.retry) and goal.distance_squared_to(entry.goal)<=4.0 and p.distance_squared_to(entry.get("start",p))<=4.0:
			entry.last = route_clock
			if clear_line(p,goal):
				route_cache.erase(id)
				actor.erase("detour")
				return goal
			return waypoint(p,goal,actor)
		if int(entry.revision)==revision and goal.distance_squared_to(entry.goal)<=0.64:
			entry.last = route_clock
			if not cached_path.is_empty() and goal!=entry.goal:
				var tail: Vector2 = cached_path[-2] if cached_path.size()>1 else p
				if clear_line(tail,goal):
					cached_path[-1] = goal
					entry.goal = goal
			while not cached_path.is_empty() and p.distance_squared_to(cached_path[0])<=0.0256: cached_path.pop_front()
			if not cached_path.is_empty() and clear_line(p,cached_path[0]):
				route_hits += 1
				return cached_path[0]
			if cached_path.is_empty() and clear_line(p,goal): return goal
			if cached_path.is_empty() and route_clock<int(entry.retry):
				return waypoint(p,goal,actor)
		# Reuse the verified prefix when only the target moved. Validate the
		# replacement final segment; a blocked tail still needs a new route.
		if not cached_path.is_empty() and int(entry.revision)==revision and goal.distance_squared_to(entry.goal)>0.64:
			moving_goals += 1
			var tail: Vector2 = cached_path[-2] if cached_path.size()>1 else p
			if clear_line(tail,goal) and clear_line(p,cached_path[0]):
				cached_path[-1] = goal
				entry.goal = goal
				entry.last = route_clock
				route_hits += 1
				return cached_path[0]
		route_cache.erase(id)
	if clear_line(p,goal): return goal
	if planning_budget<=0: return waypoint(p,goal,actor)
	planning_budget -= 1
	route_builds += 1
	var path: Array[Vector2] = build_route(p,goal)
	if path.is_empty(): route_failures += 1
	if route_cache.size()>=MAX_CACHE:
		var oldest: String = ""
		var oldest_tick: int = 2147483647
		for key in route_cache:
			if int(route_cache[key].last)<oldest_tick:
				oldest_tick = int(route_cache[key].last)
				oldest = key
		if not oldest.is_empty(): route_cache.erase(oldest)
	route_cache[id] = {"path":path,"start":p,"goal":goal,"revision":revision,"last":route_clock,"retry":route_clock+10}
	return path[0] if not path.is_empty() else waypoint(p,goal,actor)

func route_stats() -> Dictionary:
	return {"cached":route_cache.size(),"builds":route_builds,"hits":route_hits,"failures":route_failures,"budget_remaining":planning_budget,"blocked_goal_requests":blocked_goals,"moving_goal_updates":moving_goals,"invalidated_entries":invalidated_entries}
