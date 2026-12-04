extends RefCounted
## Prioritizes nearest chunks and imposes a count and soft time budget.
var pending: Array[Vector2i] = []
var last_built: int = 0
var last_usec: int = 0
var peak_usec: int = 0
var total_built: int = 0

func refresh(active: Dictionary,presented: Dictionary,center: Vector2i) -> void:
	pending.clear()
	for key in active:
		var cell: Vector2i = key
		if not presented.has(cell): pending.append(cell)
	pending.sort_custom(func(a: Vector2i,b: Vector2i) -> bool:
		var da: int = (a-center).length_squared()
		var db: int = (b-center).length_squared()
		if da!=db: return da<db
		if a.x!=b.x: return a.x<b.x
		return a.y<b.y)

func run(limit: int,time_usec: int,started: int,build: Callable) -> void:
	last_built = 0
	while not pending.is_empty() and last_built<maxi(0,limit):
		# Permit one job for progress; a single job can exceed the soft cap.
		if last_built>0 and time_usec>0 and Time.get_ticks_usec()-started>=time_usec: break
		var cell: Vector2i = pending.pop_front()
		build.call(cell)
		last_built += 1
	total_built += last_built
	last_usec = Time.get_ticks_usec()-started
	peak_usec = maxi(peak_usec,last_usec)
