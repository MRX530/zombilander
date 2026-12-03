extends RefCounted
## Local sensing is separate from outdoor noise and never fabricates actors.
const SIGHT: float = 6.5
const MEMORY: float = 5.0
const WAIT: float = 2.5

static func visible(routes,p: Vector2,facing: Vector2,target: Vector2) -> bool:
	var offset: Vector2 = target-p
	var distance: float = offset.length()
	if distance>SIGHT: return false
	if distance>1.5 and facing.length_squared()>0.01 and facing.normalized().dot(offset.normalized())<-0.25: return false
	return routes.clear(p,target)

static func hear(routes,p: Vector2,source: Vector2,radius: float) -> bool:
	if not source.is_finite() or radius<=0.0: return false
	var range_limit: float = radius if routes.clear(p,source) else radius*0.42
	return p.distance_squared_to(source)<=range_limit*range_limit

static func remember(member: Dictionary,at: Vector2) -> void:
	member.last_seen = at
	member.memory = MEMORY
	member.mode = "pursue"
	member.search_cursor = 0
	member.wait = 0.0

static func search_goal(room,routes,member: Dictionary) -> Vector2:
	# Investigate only the remembered point and authored room zones, not the
	# hidden player's position. Rotate the search order by stable actor ID.
	var p: Vector2 = member.position
	var start: int = int(member.search_cursor)
	var count: int = room.zones.size()
	for i in range(count):
		var index: int = posmod(start+i+int(member.search_bias),count)
		var zone: Dictionary = room.zones[index]
		var rect: Rect2 = zone.rect
		# A room's geometric center may be inside its bed or counter.
		# Try a bounded 3x3 sample, selecting only reachable floor.
		for v in [Vector2(0.5,0.5),Vector2(0.25,0.25),Vector2(0.75,0.75),Vector2(0.25,0.75),Vector2(0.75,0.25),Vector2(0.5,0.25),Vector2(0.5,0.75),Vector2(0.25,0.5),Vector2(0.75,0.5)]:
			var target: Vector2 = rect.position+rect.size*v
			if not routes.free_point(target) or p.distance_to(target)<0.55: continue
			if routes.path(p,target).is_empty(): continue
			member.search_cursor = start+i+1
			return target
	return p
