extends SceneTree
const WorldModel = preload("res://scripts/open_world/chunk_world.gd")
const Combat = preload("res://scripts/open_world/population/zombie_combat.gd")
const Senses = preload("res://scripts/open_world/perception/zombie_senses.gd")
const Routes = preload("res://scripts/open_world/navigation/local_routes.gd")
var checks: int = 0
var failures: int = 0
func check(ok: bool,label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+label)
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var nav = Routes.new()
	nav.obstacles.append(Rect2(4,-1,2,2))
	check(not nav.clear_line(Vector2.ZERO,Vector2(10,0)),"obstacle occlusion")
	check(not Senses.sees(Vector2.ZERO,Vector2(10,0),Vector2.RIGHT,nav.clear_line),"no vision through wall")
	check(Senses.sees(Vector2.ZERO,Vector2(0,8),Vector2.DOWN,nav.clear_line),"visible target")
	check(not Senses.sees(Vector2.ZERO,Vector2(0,8),Vector2.UP,nav.clear_line),"view cone")
	for i in range(100):
		nav.obstacles.append(Rect2(100+i*10,100,2,2))
	nav.rebuild_index()
	check(nav.nearby(Vector2.ZERO,Vector2(10,0)).size()==1,"spatial buckets exclude distant obstacles")
	check(not nav.clear_line(Vector2.ZERO,Vector2(10,0)),"indexed obstacle remains solid")
	nav.obstacles.clear()
	nav.obstacles.append(Rect2(-9,-2,4,4))
	nav.rebuild_index()
	check(not nav.clear_line(Vector2(-12,0),Vector2(-3,0)),"negative coordinate bucket crossing")
	nav.obstacles.clear()
	nav.obstacles.append(Rect2(4,-1,2,2))
	nav.rebuild_index()
	var p = Vector2.ZERO
	var record: Dictionary = {}
	var safe: bool = true
	for i in range(100):
		p = nav.advance(p,Vector2(10,0),record,0.2)
		if nav.blocked_point(p): safe = false
	check(safe and p.distance_to(Vector2(10,0))<0.3,"route around obstacle")
	var world = WorldModel.new(194,1)
	world.stream(Vector2.ZERO,9)
	for cell in world.active:
		world.active[cell].zombies.clear()
		world.dirty[cell] = true
	var actor: Dictionary = {"position":Vector2(2,2),"target":Vector2(2,2),"memory":0.0,"hp":60.0}
	world.active[Vector2i.ZERO].zombies["one"] = actor
	nav.obstacles.clear()
	var context: Dictionary = {"target":Vector2(3,2),"line_clear":nav.clear_line,"steer":nav.advance}
	world.step(0.1,context)
	check(world.simulation.attacks==["one"] and world.simulation.damage_dealt==0.0,"attack windup before damage")
	for i in range(4): world.step(0.11,context)
	check(world.simulation.damage_dealt==Combat.DAMAGE,"contact after windup")
	world.step(0.1,context)
	check(world.simulation.damage_dealt==0.0,"recovery prevents repeated damage")
	check(Combat.melee(world.state,Vector2(3,2),Vector2.LEFT,nav.clear_line)=="one" and actor.hp==30.0,"melee damages existing zombie")
	var saved: Dictionary = world.snapshot()
	var restored = WorldModel.new(1,1)
	check(restored.restore(saved),"health snapshot restore")
	restored.stream(Vector2.ZERO,9)
	check(restored.active[Vector2i.ZERO].zombies["one"].hp==30.0,"health preserved")
	check(Combat.melee(restored.state,Vector2(3,2),Vector2.LEFT,nav.clear_line)=="one" and restored.population()==0,"lethal hit removes individual")
	restored.stream(Vector2(1000,1000),9)
	restored.stream(Vector2.ZERO,9)
	check(restored.population()==0,"dead zombie never respawns")
	var scene = load("res://scenes/open_world_exploration.tscn").instantiate()
	root.add_child(scene)
	scene.set_physics_process(false)
	for cell in scene.world.active:
		scene.world.active[cell].zombies.clear()
	var pos = Vector2(16,17)
	scene.world.active[Vector2i.ZERO].zombies["visible"] = {"position":pos,"target":pos,"memory":0.0,"hp":60.0}
	var attacks: Array[String] = []
	scene.zombies.sync_visuals(Vector2(16,16),0.016,attacks)
	check(scene.zombies.actors.has("visible") and scene.zombies.actors["visible"].visual.model!=null,"real imported zombie model")
	scene.world.kill(Vector2i.ZERO,"visible")
	scene.zombies.sync_visuals(Vector2(16,16),0.016,attacks)
	check(scene.zombies.actors.is_empty() and scene.zombies.dying.has("visible"),"presentation follows death and retains bounded death animation")
	scene.zombies.sync_visuals(Vector2(16,16),1.2,attacks)
	check(scene.zombies.dying.is_empty() and scene.zombies.pool.size()==1,"death animation returns model to pool")
	scene.queue_free()
	await process_frame
	print("Open world zombies: %d checks, %d failures" % [checks,failures])
	quit(0 if failures==0 else 1)
