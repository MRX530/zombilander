extends RefCounted
const Arena = preload("res://scripts/arena.gd")
const Navigation = preload("res://scripts/navigation.gd")

static func flat(value: Vector3) -> Vector3:
	return Vector3(value.x,0,value.z)

static func melee_targets(origin: Vector3, facing: Vector3, positions: Array[Vector3], reach: float, arc: float, limit: int,extra: Array = [],radii: Array[float] = []) -> Array[int]:
	var candidates: Array[Dictionary] = []
	for i in range(positions.size()):
		var difference = flat(positions[i]-origin)
		var distance = difference.length()
		var radius = radii[i] if i<radii.size() else 0.0
		if distance>reach+radius or (distance>0.01 and facing.dot(difference/distance)<arc) or Navigation.blocked(origin,positions[i],extra):
			continue
		candidates.append({"index":i,"distance":distance})
	candidates.sort_custom(func(x,y): return x.distance<y.distance if not is_equal_approx(x.distance,y.distance) else x.index<y.index)
	var result: Array[int] = []
	for i in range(mini(limit,candidates.size())):
		result.append(candidates[i].index)
	return result

static func rect_entry(origin: Vector3,direction: Vector3,center: Vector3,half: Vector2,maximum: float) -> float:
	var start = Vector2(origin.x-center.x,origin.z-center.z)
	var ray = Vector2(direction.x,direction.z)
	var lo = 0.0
	var hi = maximum
	for axis in range(2):
		if absf(ray[axis])<0.00001:
			if absf(start[axis])>=half[axis]:
				return maximum
			continue
		var a = (-half[axis]-start[axis])/ray[axis]
		var b = (half[axis]-start[axis])/ray[axis]
		lo = maxf(lo,minf(a,b))
		hi = minf(hi,maxf(a,b))
		if lo>=hi:
			return maximum
	return lo

static func obstacle_distance(origin: Vector3,direction: Vector3,maximum: float) -> float:
	return minf(rect_entry(origin,direction,Arena.HOUSE,Navigation.HOUSE_HALF,maximum),rect_entry(origin,direction,Arena.BENCH,Navigation.BENCH_HALF,maximum))

static func first_hit(origin: Vector3,direction: Vector3,positions: Array[Vector3],radii: Array[float],maximum: float) -> Dictionary:
	direction = flat(direction).normalized()
	var best = obstacle_distance(origin,direction,maximum)
	var index = -1
	if direction.length_squared()<0.01:
		return {"index":-1,"distance":0.0}
	for i in range(positions.size()):
		var offset = flat(positions[i]-origin)
		var along = direction.dot(offset)
		var radius = radii[i] if i<radii.size() else 0.48
		var lateral_sq = maxf(0.0,offset.length_squared()-along*along)
		if lateral_sq>radius*radius:
			continue
		var half_chord = sqrt(maxf(0.0,radius*radius-lateral_sq))
		if along+half_chord<0.0:
			continue
		var entry = maxf(0.0,along-half_chord)
		if entry<best:
			best = entry
			index = i
	return {"index":index,"distance":best}

static func knockback(origin: Vector3,impulse: Vector3) -> Vector3:
	var direction = flat(impulse)
	var distance = direction.length()
	if distance<0.001:
		return origin
	var unit = direction/distance
	var allowed = obstacle_distance(origin,unit,distance)
	var target = origin+unit*maxf(0.0,minf(distance,allowed-0.03 if allowed<distance else distance))
	return Vector3(clampf(target.x,-Arena.LIMIT,Arena.LIMIT),0,clampf(target.z,-Arena.LIMIT,Arena.LIMIT))
