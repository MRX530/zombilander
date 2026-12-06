extends SceneTree
const World = preload("res://scripts/open_world/chunk_world.gd")
const Generator = preload("res://scripts/open_world/generation/chunk_generator.gd")
const Profile = preload("res://scripts/open_world/generation/finite_world.gd")
const Humans = preload("res://scripts/open_world/survivors/survivor_population.gd")
const Sim = preload("res://scripts/open_world/simulation/global_simulation.gd")
var failures: int = 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool,message: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func run() -> void:
	var world = World.new(194,0,64,Profile.TOWN_ID)
	var humans = Humans.new(194,world.profile)
	var full_usec: int = 0
	var fast_usec: int = 0
	for i in range(12):
		var cell: Vector2i = Sim.autonomous_cell(world.profile.bounds,194,i)
		var started: int = Time.get_ticks_usec()
		var full: Dictionary = Generator.generate(194,cell,world.profile)
		full_usec += Time.get_ticks_usec()-started
		started = Time.get_ticks_usec()
		var lightweight: Dictionary = Generator.generate(194,cell,world.profile,false,humans.roster.catalog.layout)
		fast_usec += Time.get_ticks_usec()-started
		check(lightweight.parcel_plan.is_empty(),"remote parcel planning skipped")
		for key in full:
			if key!="parcel_plan":
				check(full[key]==lightweight[key],"identical remote generation "+str(cell)+" "+str(key))
		check(humans.seed_remote(world,cell),"remote sector seeded once")
		check(not world.active.has(cell) and world.changed.has(cell),"no remote presentation state")
		check(not humans.seed_remote(world,cell),"duplicate remote seeding rejected")
		world.load_cell(cell)
		check(world.active[cell].buildings==full.buildings,"streamed buildings match")
		check(world.active[cell].parcel_plan==full.parcel_plan,"full parcel planning restored on stream")
		world.unload_cell(cell)
	print("REMOTE_GENERATION ",JSON.stringify({"full_ms":float(full_usec)/1000.0,"lightweight_ms":float(fast_usec)/1000.0,"cells":12,"failures":failures}))
	quit(0 if failures==0 else 1)
