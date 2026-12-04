extends SceneTree
const Heading = preload("res://scripts/open_world/perception/stable_heading.gd")
const Senses = preload("res://scripts/open_world/perception/zombie_senses.gd")
const Generator = preload("res://scripts/open_world/generation/chunk_generator.gd")
const World = preload("res://scripts/open_world/chunk_world.gd")
var checks: int = 0
var failures: int = 0
func check(ok: bool,label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+label)
func _initialize() -> void:
	call_deferred("run")
func verify_sparse_world() -> void:
	var old = World.new(194,2,64)
	old.profile.population_revision = 1
	var current = World.new(194,2,64)
	var old_total := 0
	var new_total := 0
	var valid := true
	var empty := 0
	for x in range(-4,5):
		for y in range(-4,5):
			var cell := Vector2i(x,y)
			var previous: Dictionary = old.generate(cell)
			var next: Dictionary = current.generate(cell)
			old_total += previous.zombies.size()
			new_total += next.zombies.size()
			if next.zombies.is_empty(): empty += 1
			if next.buildings!=previous.buildings: valid = false
			for id in next.zombies:
				if not previous.zombies.has(id) or Generator.blocked_spawn(next.zombies[id].position,next.buildings): valid = false
	check(new_total>0 and new_total*2<old_total and empty>40,"sparse finite world contains long quiet stretches")
	check(valid,"lower density keeps original buildings and IDs, and avoids building walls")
	print("Density near spawn, 81 cells: %d -> %d zombies, %d empty chunks" % [old_total,new_total,empty])

func verify_stable_turns() -> void:
	var turn := Heading.new()
	var initial := turn.reset(Vector2.DOWN)
	for i in range(5):
		check(is_equal_approx(turn.observe(Vector2.UP,0.05,false),initial),"one reversed sample does not flip an actor")
		turn.observe(Vector2.DOWN,0.05,false)
	for i in range(5): turn.observe(Vector2.UP,0.05,false)
	check(turn.heading==Vector2.UP,"sustained turn is accepted")
	var line := func(_a: Vector2,_b: Vector2) -> bool: return true
	var zombie := {"position":Vector2.ZERO,"facing":Vector2.ZERO,"chase_id":"a"}
	var a := {"id":"a","position":Vector2(6,0)}
	var b := {"id":"b","position":Vector2(5.9,0)}
	var context := {"humans":[a,b],"line_clear":line}
	check(Senses.select_target(zombie,context).id=="a","small changes keep the current chase target")
	b.position = Vector2(2,0)
	check(Senses.select_target(zombie,context).id=="b","much closer visible threat can still take priority")

func run() -> void:
	verify_sparse_world()
	verify_stable_turns()
	var world = World.new(194,1)
	check(World.cell_at(Vector2(-0.01,-32.01))==Vector2i(-1,-2),"negative chunk coordinates")
	check(world.generate(Vector2i(4,-3))==World.new(194,1).generate(Vector2i(4,-3)),"deterministic seed")
	world.stream(Vector2.ZERO,2)
	check(world.active.size()==2 and world.active.has(Vector2i.ZERO),"budget and center priority")
	for i in range(5): world.stream(Vector2.ZERO,2)
	check(world.active.size()==9,"bounded active window")
	var noise = World.NoiseField.new()
	noise.report_player(Vector2.ZERO,"step")
	check(not noise.audible_at(Vector2(10,0)) and noise.strongest_at(Vector2(10,0)).is_empty(),"walking is inaudible beyond its short reach")
	noise.report_player(Vector2.ZERO,"run")
	check(noise.strongest_at(Vector2(10,0)).get("player_kind")=="run","running reaches a zombie beyond walking range")
	noise.advance(0.75)
	check(noise.player_signal().radius<6.0 and noise.strongest_at(Vector2(10,0)).is_empty(),"simulation and HUD share a fading reach")
	noise.report_activity(Vector2.ZERO,1,true)
	check(noise.player_signal().kind=="run","survivor noise stays outside the player's gauge")
	check(World.hearing_radius(5,false)>World.hearing_radius(1,false),"more people create more noise")
	check(World.hearing_radius(5,true)>World.hearing_radius(5,false),"fighting attracts from farther")
	check(World.hearing_radius(1,true,1)>World.hearing_radius(5,true),"gunshot attracts from farther")
	check(world.report_activity(Vector2.ZERO,0,false)==0.0 and world.sounds.is_empty(),"silence")
	# Controlled existing individuals at a seam: the noisy fight attracts only
	# the nearby zombie, including across the boundary. No wave spawner.
	var origin = Vector2i.ZERO
	var destination = Vector2i(1,0)
	for cell in world.active:
		world.active[cell].zombies.clear()
		world.dirty[cell] = true
	world.active[origin].zombies["near"] = {"position":Vector2(31.9,15),"target":Vector2(31.9,15),"memory":0.0}
	world.active[Vector2i(-1,-1)].zombies["far"] = {"position":Vector2(-30,-30),"target":Vector2(-30,-30),"memory":0.0}
	world.report_activity(Vector2(36,15),3,true)
	world.step(0.25)
	check(world.active[destination].zombies.has("near") and not world.active[origin].zombies.has("near"),"migration across loaded seam")
	check(world.active[Vector2i(-1,-1)].zombies["far"].position==Vector2(-30,-30),"distant zombie not attracted")
	check(world.population()==2,"noise never creates zombies")
	check(world.kill(destination,"near"),"existing zombie can die")
	world.stream(Vector2(1000,1000),2)
	check(world.active.size()==2,"distant chunks unload")
	for i in range(5): world.stream(Vector2.ZERO,2)
	check(not world.active[destination].zombies.has("near") and not world.active[origin].zombies.has("near"),"no respawn after revisit")
	var saved: Dictionary = world.snapshot()
	var restored = World.new(1,1)
	check(restored.restore(saved),"restore population snapshot")
	for i in range(5): restored.stream(Vector2.ZERO,2)
	check(restored.population()==1 and restored.active[Vector2i(-1,-1)].zombies.has("far"),"death and surviving population preserved")
	check(not restored.restore({"version":2}),"invalid snapshot rejected")
	print("Open world chunks: %d checks, %d failures" % [checks,failures])
	quit(0 if failures==0 else 1)
