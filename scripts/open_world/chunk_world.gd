extends RefCounted
## Pure simulation foundation for a separate open-world mode.
## No dependency on the arena, WaveDirector, faction system, or scene nodes.
const CHUNK_SIZE: float = 32.0
const MAX_SOUNDS: int = 32
const MAX_RADIUS: int = 3
var world_seed: int
var radius: int
var active: Dictionary = {}
# Only changed populations are retained when a chunk leaves the active window.
var changed: Dictionary = {}
var dirty: Dictionary = {}
var sounds: Array[Dictionary] = []

func _init(seed_value: int = 1, load_radius: int = 2) -> void:
	world_seed = seed_value
	radius = clampi(load_radius,0,MAX_RADIUS)

static func cell_at(position: Vector2) -> Vector2i:
	return Vector2i(floori(position.x/CHUNK_SIZE),floori(position.y/CHUNK_SIZE))

func generate(cell: Vector2i) -> Dictionary:
	var rng = RandomNumberGenerator.new()
	rng.seed = hash([world_seed,cell.x,cell.y])
	var biome: int = rng.randi_range(0,2)
	var road: bool = posmod(cell.x,4)==0 or posmod(cell.y,4)==0
	var zombies: Dictionary = {}
	var count: int = rng.randi_range(0,5) if road else rng.randi_range(0,2)
	for i in range(count):
		var id: String = "%d:%d:%d" % [cell.x,cell.y,i]
		var p: Vector2 = Vector2(cell)*CHUNK_SIZE+Vector2(rng.randf_range(2.0,30.0),rng.randf_range(2.0,30.0))
		zombies[id] = {"position":p,"target":p,"memory":0.0}
	return {"cell":cell,"biome":biome,"road":road,"zombies":zombies}

func load_cell(cell: Vector2i) -> void:
	if active.has(cell): return
	var data: Dictionary = generate(cell)
	if changed.has(cell):
		data.zombies = changed[cell].duplicate(true)
	active[cell] = data

func unload_cell(cell: Vector2i) -> void:
	if not active.has(cell): return
	if dirty.has(cell):
		changed[cell] = active[cell].zombies.duplicate(true)
		dirty.erase(cell)
	active.erase(cell)

# At most load_budget new chunks per call. Unload immediately outside the
# window, then prioritize the nearest cells to the current player chunk.
func stream(position: Vector2,load_budget: int = 2) -> void:
	var center: Vector2i = cell_at(position)
	for key in active.keys():
		var cell: Vector2i = key
		if maxi(absi(cell.x-center.x),absi(cell.y-center.y))>radius:
			unload_cell(cell)
	var missing: Array[Vector2i] = []
	for x in range(-radius,radius+1):
		for y in range(-radius,radius+1):
			var cell: Vector2i = center+Vector2i(x,y)
			if not active.has(cell): missing.append(cell)
	missing.sort_custom(func(a: Vector2i,b: Vector2i) -> bool:
		var da: int = (a-center).length_squared()
		var db: int = (b-center).length_squared()
		if da!=db: return da<db
		if a.x!=b.x: return a.x<b.x
		return a.y<b.y)
	for i in range(mini(missing.size(),maxi(0,load_budget))):
		load_cell(missing[i])

# Game adapters should report actual nearby people, fights and shots, not
# synthesize enemies from noise. People count increases audibility sublinearly.
static func hearing_radius(people: int,fighting: bool,shots: int = 0) -> float:
	if people<=0 and shots<=0: return 0.0
	var crowd: float = sqrt(float(clampi(people,0,64)))
	var reach: float = 3.0+3.0*crowd if people>0 else 0.0
	if fighting and people>0: reach += 12.0+3.0*crowd
	if shots>0: reach += 35.0+8.0*sqrt(float(clampi(shots,0,16)))
	return minf(96.0,reach)

func report_activity(position: Vector2,people: int,fighting: bool,shots: int = 0) -> float:
	var reach: float = hearing_radius(people,fighting,shots)
	if reach<=0.0: return reach
	if sounds.size()>=MAX_SOUNDS: sounds.pop_front()
	sounds.append({"position":position,"radius":reach,"remaining":3.0})
	return reach

func population() -> int:
	var count: int = 0
	for data in active.values(): count += data.zombies.size()
	return count

func kill(cell: Vector2i,id: String) -> bool:
	if not active.has(cell) or not active[cell].zombies.has(id): return false
	active[cell].zombies.erase(id)
	dirty[cell] = true
	return true

# Bounded simulation: only active zombies hear and move. Existing individuals
# migrate between loaded cells; their original cell never generates replacements.
func step(delta: float) -> void:
	var dt: float = clampf(delta,0.0,0.25)
	if dt<=0.0: return
	var transfers: Array[Dictionary] = []
	for key in active.keys():
		var cell: Vector2i = key
		var zombies: Dictionary = active[cell].zombies
		for id in zombies.keys():
			var z: Dictionary = zombies[id]
			var p: Vector2 = z.position
			var best: float = 0.0
			for event in sounds:
				var distance: float = p.distance_to(event.position)
				var score: float = (float(event.radius)-distance)*float(event.remaining)/3.0
				if score>best:
					best = score
					z.target = event.position
					z.memory = 5.0
			if best<=0.0: z.memory = maxf(0.0,float(z.memory)-dt)
			if z.memory<=0.0: continue
			var goal: Vector2 = z.target
			var next: Vector2 = p.move_toward(goal,1.4*dt)
			var destination: Vector2i = cell_at(next)
			if not active.has(destination):
				dirty[cell] = true
				continue
			z.position = next
			dirty[cell] = true
			if destination!=cell:
				transfers.append({"from":cell,"to":destination,"id":id,"zombie":z})
	for item in transfers:
		active[item.from].zombies.erase(item.id)
		active[item.to].zombies[item.id] = item.zombie
		dirty[item.from] = true
		dirty[item.to] = true
	for i in range(sounds.size()-1,-1,-1):
		sounds[i].remaining -= dt
		if sounds[i].remaining<=0.0: sounds.remove_at(i)

# Variant-compatible data for a future independent open-world save slot.
# Save only changed chunks, never the entire generated world.
func snapshot() -> Dictionary:
	var populations: Dictionary = changed.duplicate(true)
	for cell in dirty:
		if active.has(cell): populations[cell] = active[cell].zombies.duplicate(true)
	return {"version":1,"seed":world_seed,"populations":populations}

func restore(data: Dictionary) -> bool:
	if data.get("version")!=1 or not data.get("seed") is int or not data.get("populations") is Dictionary: return false
	for cell in data.populations:
		if not cell is Vector2i or not data.populations[cell] is Dictionary: return false
		for id in data.populations[cell]:
			var z = data.populations[cell][id]
			if not id is String or not z is Dictionary: return false
			if not z.get("position") is Vector2 or not z.get("target") is Vector2: return false
			if not z.position.is_finite() or not z.target.is_finite() or cell_at(z.position)!=cell: return false
			if not (z.get("memory") is float or z.get("memory") is int): return false
			if not is_finite(float(z.memory)) or float(z.memory)<0.0: return false
	world_seed = data.seed
	changed = data.populations.duplicate(true)
	active.clear()
	dirty.clear()
	sounds.clear()
	return true
