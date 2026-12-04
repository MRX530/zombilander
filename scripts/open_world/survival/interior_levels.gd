extends RefCounted
## Stable cutaway floor topology. No change to exterior site identity or stock.
const Routes = preload("res://scripts/open_world/survival/interior_routes.gd")
const HEIGHT: float = 3.2
const LABELS := {-1:"Sótano",0:"Planta baja",1:"Segundo piso",2:"Azotea"}
const ENTRY := Vector2(0,2.35)

static func available(kind: String,site: String,seed_value: int) -> Array[int]:
	var result: Array[int] = [0]
	var roll: int = posmod(hash([seed_value,site,"INT10"]),100)
	if kind in ["warehouse","hardware","clinic"] or roll<40: result.push_front(-1)
	if kind in ["house","clinic","shop","pharmacy"] or roll<50: result.append(1)
	result.append(2)
	return result

static func adjacent(levels: Array[int],floor_id: int,direction: int) -> int:
	var i: int = levels.find(floor_id)
	if i<0 or absi(direction)!=1: return floor_id
	var j: int = i+direction
	return levels[j] if j>=0 and j<levels.size() else floor_id

static func label(floor_id: int) -> String:
	return LABELS.get(floor_id,"Planta baja")

static func choose_landing(room) -> Vector2:
	var routes = Routes.new()
	routes.update(room)
	# Front central corridor is intentionally kept free. Alternatives avoid
	# furniture layouts and never create a stair through a solid partition.
	var entry: Vector2 = room.entry_point()
	for offset in [Vector2(0,-1.0),Vector2(0,-1.5),Vector2(-1.0,-1.2),Vector2(1.0,-1.2),Vector2(0,-2.5),Vector2(-1.25,-2.0),Vector2(1.25,-2.0)]:
		var point: Vector2 = entry+offset
		if routes.free_point(point,0.42) and not routes.path(entry,point).is_empty(): return point
	# Large or compact authored layouts may put a cabinet near the first seven samples.
	for z in range(1,8):
		for x in [0.0,-0.75,0.75,-1.5,1.5]:
			var point: Vector2 = entry+Vector2(x,-float(z)*0.25)
			if routes.free_point(point,0.42) and not routes.path(entry,point).is_empty(): return point
	return Vector2.INF

static func spawn(_room,routes,landing: Vector2,occupied: Callable) -> Vector2:
	if not landing.is_finite() or not routes.free_point(landing,0.30): return Vector2.INF
	for offset in [Vector2(0,-0.85),Vector2(-0.85,0),Vector2(0.85,0),Vector2(0,0.85),Vector2(-0.65,-0.65),Vector2(0.65,-0.65),Vector2.ZERO]:
		var p: Vector2 = landing+offset
		if routes.free_point(p,0.32) and routes.clear(landing,p,0.30) and not occupied.call(p): return p
	return Vector2.INF
