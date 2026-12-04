extends RefCounted
## Small bounded local pathfinder, rebuilt only on changes to door states.
const STEP: float = 0.25
const RADIUS: float = 0.30
var grid = AStarGrid2D.new()
var obstacles: Array[Rect2] = []
var room_width: float = 0.0
var room_depth: float = 8.0
var signature: String = ""
var rebuilds: int = 0
var portal_depth: float = 0.0
var portal_half_width: float = 0.625
var stair_block: Rect2 = Rect2()

func update(room) -> void:
	var states: Array = [room.entrance_state,room.get_instance_id(),room.damage.revision,portal_depth,stair_block]
	for id in room.fixture_nodes: states.append([id,room.fixture_nodes[id].state])
	var key: String = str(states)
	if key==signature: return
	signature = key
	room_width = room.room_width
	room_depth = room.room_depth
	obstacles.assign(room.solid_footprints)
	if stair_block.has_area(): obstacles.append(stair_block)
	# Upper-floor pathfinding may never cut across an open stairwell.
	var opening: Rect2 = room.architecture.get("stair_opening",Rect2())
	if room.floor_id==1 and opening.has_area(): obstacles.append(opening)
	for id in room.fixture_nodes:
		var fixture: Dictionary = room.fixture_nodes[id]
		if id.begins_with("window_") or fixture.state in ["open","broken"]: continue
		var p = Vector2(fixture.at.x,fixture.at.z)
		obstacles.append(Rect2(p-Vector2(float(fixture.width)*0.5,0.06),Vector2(float(fixture.width),0.12)))
	if room.entrance_state in ["closed","barred"]:
		obstacles.append(room.entrance_rect())
	var half: int = floori(room_width*0.5/STEP)
	var deep: int = floori(room_depth*0.5/STEP)
	grid.region = Rect2i(-half,-deep,2*half+1,2*deep+1+ceili(portal_depth/STEP))
	grid.cell_size = Vector2.ONE*STEP
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	grid.update()
	for y in range(grid.region.position.y,grid.region.end.y):
		for x in range(grid.region.position.x,grid.region.end.x):
			var id = Vector2i(x,y)
			grid.set_point_solid(id,not free_point(Vector2(id)*STEP,RADIUS))
	rebuilds += 1

func free_point(p: Vector2,radius: float = RADIUS) -> bool:
	if absf(p.x)>room_width*0.5-radius or p.y<-room_depth*0.5+radius: return false
	var edge: float = room_depth*0.5
	if p.y>edge-radius:
		if portal_depth<=0.0 or p.y>edge+portal_depth-radius: return false
		# The portal is a narrow lane through the actual facade, not an expanded room.
		if absf(p.x)>portal_half_width-radius: return false
		if p.y<edge+radius and absf(p.x)>0.45-radius: return false
	for rect in obstacles:
		if rect.grow(radius).has_point(p): return false
	return true

func clear(a: Vector2,b: Vector2,radius: float = 0.015) -> bool:
	var count: int = maxi(1,ceili(a.distance_to(b)/0.10))
	for i in range(count+1):
		if not free_point(a.lerp(b,float(i)/count),radius): return false
	return true

func closest_cell(p: Vector2) -> Vector2i:
	var center: Vector2i = Vector2i((p/STEP).round())
	var best: Vector2i = Vector2i(9999,9999)
	var d: float = INF
	for y in range(-4,5):
		for x in range(-4,5):
			var cell: Vector2i = center+Vector2i(x,y)
			if not grid.region.has_point(cell) or grid.is_point_solid(cell): continue
			var distance: float = (Vector2(cell)*STEP).distance_squared_to(p)
			if distance<d and clear(p,Vector2(cell)*STEP,0.015):
				best = cell
				d = distance
	return best

func path(a: Vector2,b: Vector2) -> PackedVector2Array:
	if clear(a,b,RADIUS): return PackedVector2Array([b])
	var start: Vector2i = closest_cell(a)
	var goal: Vector2i = closest_cell(b)
	if not grid.region.has_point(start) or not grid.region.has_point(goal): return PackedVector2Array()
	var points: PackedVector2Array = grid.get_point_path(start,goal)
	# The start can be between grid centers. Retain it until safely reached.
	return points
