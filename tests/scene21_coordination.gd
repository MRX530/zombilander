extends SceneTree
const World = preload("res://scripts/open_world/chunk_world.gd")
const Nav = preload("res://scripts/open_world/navigation/local_routes.gd")
const Crowd = preload("res://scripts/open_world/population/zombie_coordination.gd")
const Combat = preload("res://scripts/open_world/population/zombie_combat.gd")
const NoiseField = preload("res://scripts/open_world/perception/noise_field.gd")
var checks: int = 0
var failures: int = 0
func _initialize() -> void: call_deferred("run")
func check(ok: bool,label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+label)
func run() -> void:
	var nav := Nav.new()
	var sound := NoiseField.new()
	var victim := Vector2(16,16)
	nav.obstacles.append(Rect2(18,14,1,4))
	sound.report_player(victim,"step")
	check(sound.strongest_at(Vector2(20,16),nav.clear_line).is_empty(),"wall muffles footsteps")
	sound.report_player(victim,"horn")
	check(sound.strongest_at(Vector2(20,16),nav.clear_line).get("player_kind")=="horn","loud signal crosses wall")
	nav.obstacles.clear()
	var crowd := Crowd.new()
	crowd.register("one",{"position":Vector2.ZERO})
	crowd.register("two",{"position":Vector2(0.7,0)})
	var step: Vector2 = crowd.separate("one",Vector2.ZERO,Vector2(0.2,0),nav.clear_line)
	check(step.distance_to(Vector2(0.7,0))>=Crowd.SPACING,"sidestep avoids overlap")
	check(step.length()<=0.201 and crowd.candidates_checked<=4,"bounded sidestep")
	crowd.started("player")
	crowd.started("player")
	check(not crowd.allowed("player") and crowd.allowed("survivor"),"independent attack budgets")
	var locked: Dictionary = {"position":Vector2.ZERO,"windup":0.05,"cooldown":0.0}
	var hit: Dictionary = Combat.tick_attack(locked,Vector2(1,0),0.05,nav.clear_line,false)
	check(hit.damage==Combat.DAMAGE,"already committed attack completes")
	nav.obstacles.append(Rect2(0.4,-0.2,0.2,0.4))
	locked.windup = 0.05
	hit = Combat.tick_attack(locked,Vector2(1,0),0.05,nav.clear_line,false)
	check(hit.damage==0.0,"committed attack cannot hit through walls")
	nav.obstacles.clear()
	var world := World.new(194,1)
	world.stream(victim,9)
	for cell in world.active: world.active[cell].zombies.clear()
	var actors: Dictionary = world.active[Vector2i.ZERO].zombies
	for i in range(8):
		var p: Vector2 = victim+Vector2.from_angle(i*TAU/8.0)*3.7
		actors[str(i)] = {"position":p,"target":p,"memory":0.0,"hp":60.0,"facing":(victim-p).normalized()}
	var context: Dictionary = {"target":victim,"line_clear":nav.clear_line,"steer":nav.advance,"focus":victim,"distance_lod":true}
	var peak: int = 0
	var contact: float = 0.0
	var attackers: Dictionary = {}
	var min_spacing: float = INF
	var start: int = Time.get_ticks_usec()
	for i in range(240):
		world.step(0.05,context)
		var active: int = 0
		var positions: Array[Vector2] = []
		for id in actors:
			var z: Dictionary = actors[id]
			if z.windup>0.0: active += 1
			for other in positions: min_spacing = minf(min_spacing,other.distance_to(z.position))
			positions.append(z.position)
		for id in world.simulation.attacks: attackers[id] = true
		peak = maxi(peak,active)
		contact += world.simulation.damage_dealt
	var elapsed: float = (Time.get_ticks_usec()-start)/1000.0
	check(peak==2,"at most two simultaneous windups")
	check(attackers.size()>=4,"multiple attackers get turns")
	check(min_spacing>=Crowd.SPACING-0.001,"crowd does not overlap")
	check(contact>0.0,"contact damage still works")
	check(actors.size()==8,"identities preserved")
	# Dense stress scenario, using the same authoritative model with 64 actors.
	actors.clear()
	for i in range(64):
		var p: Vector2 = victim+Vector2(float(i%8)-3.5,float(i/8)-3.5)*1.2
		actors[str(i)] = {"position":p,"target":p,"memory":0.0,"hp":60.0,"facing":(victim-p).normalized()}
	start = Time.get_ticks_usec()
	var stress_peak: int = 0
	for tick in range(120):
		world.step(0.05,context)
		var active: int = 0
		for z in actors.values():
			if z.windup>0.0: active += 1
		stress_peak = maxi(stress_peak,active)
	var stress_ms: float = (Time.get_ticks_usec()-start)/1000.0/120.0
	check(actors.size()==64 and stress_peak==2,"dense simulation keeps actor identities and attack cap")
	print("SCENE21_STRESS ",JSON.stringify({"actors":64,"ticks":120,"mean_ms_per_tick":stress_ms,"peak_windups":stress_peak}))
	print("SCENE21 ",JSON.stringify({"checks":checks,"failures":failures,"peak_windups":peak,"unique_attackers":attackers.size(),"minimum_spacing":min_spacing,"elapsed_ms":elapsed,"ticks":240,"actors":8}))
	quit(0 if failures==0 else 1)
