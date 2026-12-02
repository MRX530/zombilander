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

static func build_mesh() -> NavigationMesh:
	var mesh = NavigationMesh.new()
	var xs = [-Arena.LIMIT,-6.5,-3.5,3.5,Arena.LIMIT]
	var zs = [-Arena.LIMIT,-6.0,0.0,1.0,3.0,Arena.LIMIT]
	var vertices = PackedVector3Array()
	for z in zs:
		for x in xs:
			vertices.append(Vector3(x,0,z))
	mesh.set_vertices(vertices)
	for row in range(zs.size()-1):
		for col in range(xs.size()-1):
			var midpoint = Vector3((xs[col]+xs[col+1])*0.5,0,(zs[row]+zs[row+1])*0.5)
			if Navigation.inside(midpoint,Arena.HOUSE,Vector2(3.5,3.0)) or Navigation.inside(midpoint,Arena.BENCH,Vector2(1.5,1.0)):
				continue
			var a = row*xs.size()+col
			# Triangles share exact edges and all boundaries lie on the navigation raster grid.
			mesh.add_polygon(PackedInt32Array([a,a+xs.size(),a+xs.size()+1]))
			mesh.add_polygon(PackedInt32Array([a,a+xs.size()+1,a+1]))
	return mesh

func next_waypoint(origin: Vector3,goal: Vector3) -> Vector3:
	path_queries += 1
	var extra = all_rects()
	for rect in extra:
		if Navigation.segment_hits(origin,goal,rect[0],rect[1]):
			return Navigation.waypoint(origin,goal,extra)
	var start = Navigation.free_point(origin)
	var end = Navigation.free_point(goal)
	if not Navigation.blocked(start,end):
		return end
	var map = region.get_navigation_map()
	if map.is_valid() and NavigationServer3D.map_get_iteration_id(map)>0:
		for optimize in [true,false]:
			var route = NavigationServer3D.map_get_path(map,start,end,optimize)
			if route.size()>=2 and route[0].distance_to(start)<0.8 and route[-1].distance_to(end)<0.8:
				for p in route:
					if p.distance_to(start)>0.22:
						if not Navigation.blocked(start,p,extra):
							navmesh_queries += 1
							return p
						break
	# During synchronization or if the route crosses an edge, use the exact
	# visibility graph rather than send an actor through a wall.
	return Navigation.waypoint(origin,goal,extra)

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
