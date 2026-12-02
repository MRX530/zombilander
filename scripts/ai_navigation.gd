extends Node3D
const Navigation = preload("res://scripts/navigation.gd")
const Arena = preload("res://scripts/arena.gd")
var region: NavigationRegion3D
var path_queries: int = 0
var navmesh_queries: int = 0
var extra_rects: Array = []
var world_rects: Array = []

func all_rects() -> Array:
	return extra_rects+world_rects

func _ready() -> void:
	# A rectangular polygon mesh fits this flat district exactly. Cutouts include
	# clearance for the central building and workbench; cells share vertices.
	region = NavigationRegion3D.new()
	region.navigation_mesh = build_mesh()
	add_child(region)
	NavigationServer3D.map_set_use_async_iterations(region.get_navigation_map(),false)

func set_world_rects(rects: Array) -> void:
	world_rects = rects.duplicate(true)
	region.navigation_mesh = build_mesh(world_rects)

static func build_mesh(extra: Array = []) -> NavigationMesh:
	var mesh = NavigationMesh.new()
	# Align cuts with the navigation server's 0.25m quantization. Very
	# narrow cells formerly collapsed when the server merged polygon edges.
	var rects: Array = []
	var raw = [[Arena.HOUSE,Vector2(3.5,3.0)],[Arena.BENCH,Vector2(1.5,1.0)]]+extra
	var xs: Array[float] = [-Arena.LIMIT,Arena.LIMIT]
	var zs: Array[float] = [-Arena.LIMIT,Arena.LIMIT]
	for rect in raw:
		var center: Vector3 = rect[0]
		var half: Vector2 = rect[1]+Vector2.ONE*0.08
		var left = clampf(floorf((center.x-half.x)*4.0)/4.0,-Arena.LIMIT,Arena.LIMIT)
		var right = clampf(ceilf((center.x+half.x)*4.0)/4.0,-Arena.LIMIT,Arena.LIMIT)
		var front = clampf(floorf((center.z-half.y)*4.0)/4.0,-Arena.LIMIT,Arena.LIMIT)
		var back = clampf(ceilf((center.z+half.y)*4.0)/4.0,-Arena.LIMIT,Arena.LIMIT)
		rects.append([Vector3((left+right)*0.5,0,(front+back)*0.5),Vector2((right-left)*0.5,(back-front)*0.5)])
		for xx in [left,right]:
			if not xs.has(xx): xs.append(xx)
		for zz in [front,back]:
			if not zs.has(zz): zs.append(zz)
	xs.sort()
	zs.sort()
	var vertices = PackedVector3Array()
	for z in zs:
		for xx in xs: vertices.append(Vector3(xx,0,z))
	mesh.set_vertices(vertices)
	for row in range(zs.size()-1):
		for col in range(xs.size()-1):
			var midpoint = Vector3((xs[col]+xs[col+1])*0.5,0,(zs[row]+zs[row+1])*0.5)
			var blocked_cell = false
			for rect in rects:
				if Navigation.inside(midpoint,rect[0],rect[1]):
					blocked_cell = true
					break
			if blocked_cell: continue
			var a = row*xs.size()+col
			mesh.add_polygon(PackedInt32Array([a,a+xs.size(),a+xs.size()+1,a+1]))
	return mesh

func next_waypoint(origin: Vector3,goal: Vector3) -> Vector3:
	path_queries += 1
	var extra = all_rects()
	var start = Navigation.free_point(origin,extra)
	var end = Navigation.free_point(goal,extra)
	if start.distance_squared_to(origin)>0.001: return start
	if not Navigation.blocked(start,end,extra): return end
	var map = region.get_navigation_map()
	if map.is_valid() and NavigationServer3D.map_get_iteration_id(map)>0:
		for optimize in [true,false]:
			var route = NavigationServer3D.map_get_path(map,start,end,optimize)
			if route.size()>=2 and route[0].distance_to(start)<0.8 and route[-1].distance_to(end)<0.8:
				var chosen = start
				for point in route:
					if point.distance_to(start)<0.15: continue
					if Navigation.blocked(start,point,extra): break
					chosen = point
				if chosen.distance_to(start)>0.1:
					navmesh_queries += 1
					return chosen
	# Fallback considers only nearby obstacles first; every returned segment
	# is checked against the entire world before use.
	var local: Array = []
	for rect in extra:
		if Navigation.segment_hits(start,end,rect[0],rect[1]+Vector2.ONE*3.0) or start.distance_to(rect[0])<6.0: local.append(rect)
	var next = Navigation.waypoint(start,end,local)
	if next.distance_to(start)>0.1 and not Navigation.blocked(start,next,extra): return next
	return Navigation.waypoint(start,end,extra)

func steer(origin: Vector3,goal: Vector3,state: Dictionary,delta: float) -> Vector3:
	state["route_clock"] = float(state.get("route_clock",0.0))-delta
	var last: Vector3 = state.get("route_goal",Vector3.INF)
	var next: Vector3 = state.get("route_next",origin)
	if state["route_clock"]<=0.0 or goal.distance_to(last)>0.85 or origin.distance_to(next)<0.20 or Navigation.blocked(origin,next,all_rects()):
		next = next_waypoint(origin,goal)
		state["route_next"] = next
		state["route_goal"] = goal
		state["route_clock"] = 0.45
	return next

static func move_safe(origin: Vector3,step: Vector3,extra: Array = []) -> Vector3:
	var target = origin+step
	target.x = clampf(target.x,-Arena.LIMIT,Arena.LIMIT)
	target.z = clampf(target.z,-Arena.LIMIT,Arena.LIMIT)
	# Recover actors already within the obstacle margin (e.g. a legacy save).
	var free = Navigation.free_point(origin,extra)
	if free.distance_squared_to(origin)>0.001:
		return origin.move_toward(free,step.length())
	if not Navigation.blocked(origin,target,extra):
		return target
	var x_only = Vector3(target.x,0,origin.z)
	var z_only = Vector3(origin.x,0,target.z)
	if not Navigation.blocked(origin,x_only,extra):
		return x_only
	if not Navigation.blocked(origin,z_only,extra):
		return z_only
	return origin
