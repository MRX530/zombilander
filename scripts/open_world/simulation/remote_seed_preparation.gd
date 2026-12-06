extends RefCounted
## Pure derived data, owned exclusively by a low-priority worker until joined.
const Profile = preload("res://scripts/open_world/generation/finite_world.gd")
const Generator = preload("res://scripts/open_world/generation/chunk_generator.gd")
const Roster = preload("res://scripts/open_world/survivors/settlement_residents.gd")
var worker: Thread
var ready: Dictionary = {}
var index: int = -1
var completed: int = 0
var start_failures: int = 0

static func prepare(seed_value: int,cell: Vector2i,size: int,layout_id: String,revision: int) -> Dictionary:
	var profile = Profile.new(seed_value,size)
	profile.layout_id = layout_id
	profile.population_revision = revision
	var roster = Roster.new(seed_value,profile)
	var data: Dictionary = Generator.generate(seed_value,cell,profile,false,roster.catalog.layout)
	var plans: Dictionary = {}
	for sid in data.get("settlement_membership",{}).values():
		if sid!="" and not plans.has(sid): plans[sid] = roster.plan(sid)
	return {"cell":cell,"data":data,"plans":plans}

func poll() -> void:
	if worker==null or worker.is_alive(): return
	ready = worker.wait_to_finish()
	worker = null
	completed += 1

func request(seed_value: int,cell: Vector2i,profile: Profile,slot: int) -> void:
	if worker!=null or not ready.is_empty(): return
	index = slot
	worker = Thread.new()
	if worker.start(prepare.bind(seed_value,cell,profile.bounds.size.x,profile.layout_id,profile.population_revision),Thread.PRIORITY_LOW)!=OK:
		worker = null
		index = -1
		start_failures += 1

func take(slot: int) -> Dictionary:
	poll()
	if index!=slot or ready.is_empty(): return {}
	var result: Dictionary = ready
	ready = {}
	index = -1
	return result

func stop() -> void:
	if worker!=null:
		worker.wait_to_finish()
		worker = null
	ready.clear()
	index = -1
