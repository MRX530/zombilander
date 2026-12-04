extends RefCounted
const Grid = preload("res://scripts/open_world/core/chunk_coordinates.gd")
const State = preload("res://scripts/open_world/persistence/chunk_state.gd")
const MAX_RADIUS: int = 3
var radius: int

func _init(load_radius: int = 2) -> void:
	radius = clampi(load_radius,0,MAX_RADIUS)

# At most load_budget new chunks per call. Unload immediately outside the
# window, then prioritize the nearest cells to the current player chunk.
func stream(state: State,position: Vector2,load_budget: int = 2) -> void:
	var center: Vector2i = Grid.cell_at(position)
	for key in state.active.keys():
		var cell: Vector2i = key
		if maxi(absi(cell.x-center.x),absi(cell.y-center.y))>radius:
			state.unload_cell(cell)
	var missing: Array[Vector2i] = []
	for x in range(-radius,radius+1):
		for y in range(-radius,radius+1):
			var cell: Vector2i = center+Vector2i(x,y)
			if not state.active.has(cell) and (state.profile==null or state.profile.contains(cell)): missing.append(cell)
	missing.sort_custom(func(a: Vector2i,b: Vector2i) -> bool:
		var da: int = (a-center).length_squared()
		var db: int = (b-center).length_squared()
		if da!=db: return da<db
		if a.x!=b.x: return a.x<b.x
		return a.y<b.y)
	for i in range(mini(missing.size(),maxi(0,load_budget))):
		state.load_cell(missing[i])
