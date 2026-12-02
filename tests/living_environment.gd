extends SceneTree
const Checkpoint = preload("res://scripts/checkpoint.gd")
const Nav = preload("res://scripts/navigation.gd")
var checks = 0
var failures = 0
func check(ok: bool,label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+label)
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var game = load("res://scenes/arena.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.checkpoint_path = "user://living-environment.cfg"
	Checkpoint.erase(game.checkpoint_path)
	game.start_game(1)
	await process_frame
	var life = game.arena.living
	var terrain = game.arena.terrain
	check(life.birds.size() in [4,6] and life.motes.size() in [6,12],"bounded ambient actors")
	check(terrain.wind_materials.size()==2,"grass and canopy wind materials")
	check(life.litter.size() in [10,20] and life.puddles.size() in [4,6],"bounded road detail counts")
	for prop in game.arena.solid_props:
		check(not terrain.scatter_allowed(prop.rect[0],game.arena.HOUSE,game.arena.BENCH,[],game.arena.solid_rects),"vegetation excludes "+prop.label)
	check(not terrain.scatter_allowed(Vector3(0,0,-22),game.arena.HOUSE,game.arena.BENCH,[],game.arena.solid_rects),"north road stays clear")
	var grass_batch = terrain.get_child(0) as MultiMeshInstance3D
	var clear_grass = true
	for i in range(grass_batch.multimesh.instance_count):
		var p: Vector3 = grass_batch.multimesh.get_instance_transform(i).origin
		if not terrain.scatter_allowed(p,game.arena.HOUSE,game.arena.BENCH,[],game.arena.solid_rects):
			clear_grass = false
			break
	check(clear_grass,"actual grass instances avoid registered obstacles")
	life.step(0.0,Vector3(0,0,6),false,0,0.0)
	var paper_before: Vector3 = life.litter[2].position
	life.step(1.0,Vector3(0,0,6),false,3,0.0)
	check(life.litter[2].visible and life.litter[2].position.distance_to(paper_before)>0.2,"wind moves road debris")
	check(life.puddles[0].visible and life.wetness>0.4,"rain forms puddles")
	life.step(0.0,Vector3(0,0,6),false,0,0.0)
	check(not life.puddles[0].visible,"dry weather clears puddles")
	life.step(0.0,Vector3(39,0,39),false,0,0.0)
	check(not life.litter[2].visible,"distant debris culled")
	var before: Vector3 = life.birds[0].node.position
	life.step(1.0,Vector3(4,0,5),false,0,0.0)
	check(life.birds[0].node.visible and life.birds[0].node.position.distance_to(before)>0.2,"flock actually moves")
	terrain.step_wind(1.0,3,false)
	check(terrain.wind_strength>0.8 and terrain.wind_materials[0].get_shader_parameter("wind_clock")>0.0,"storm moves vegetation")
	game.remaining = 80.0
	game.district.apply_weather(0.0,true)
	var noon = game.arena.light.light_energy
	game.remaining = 4.0
	game.district.apply_weather(0.0,true)
	check(game.arena.light.light_energy<noon and game.arena.porch_light.light_energy>0.0,"gradual dusk and refuge lights")
	life.step(1.0,Vector3(4,0,5),true,0,0.0)
	check(not life.birds[0].node.visible and life.motes[0].visible and life.fire_light.light_energy>0.8,"night ambience")
	life.step(1.0,Vector3(-28,0,-18),true,0,0.0)
	check(life.lamp_lights[0].light_energy>0.0 and life.lamp_lights[1].light_energy==0.0,"nearby lamps only")
	life.set_reduced(true)
	check(not life.smoke.emitting and not life.motes[0].visible and not life.birds[0].node.visible and not life.litter[2].visible,"reduced effects")
	var stopped_clock: float = life.litter_clock
	life.step(1.0,Vector3(0,0,6),false,3,0.0)
	check(is_equal_approx(life.litter_clock,stopped_clock),"reduced effects stop debris motion")
	terrain.step_wind(2.0,3,true)
	check(terrain.wind_strength<0.01,"reduced wind")
	life.set_reduced(false)
	game.set_paused(true)
	check(life.smoke.speed_scale==0.0,"pause freezes smoke")
	game.set_paused(false)
	check(life.smoke.speed_scale==1.0,"resume smoke")
	check(game.audio_feedback.streams.has("birds") and game.audio_feedback.streams.has("fire") and game.audio_feedback.streams.has("insects"),"nature audio")
	check(Nav.blocked(life.FIRE+Vector3(-1,0,0),life.FIRE+Vector3(1,0,0),game.ai_navigation.all_rects()),"campfire solid")
	for pickup in game.pickups: pickup.node.queue_free()
	game.pickups.clear()
	var ally = game.companions.members[0]
	game.player.position = Vector3(0,0,4)
	ally.node.position = Vector3(1,0,5)
	game.companions.policy = 0
	game.companions.decide(ally,0)
	check(ally.action=="Patrullar","idle companion patrols instead of standing")
	game.begin_night()
	check(game.phase==2 and game.pending>0 and not game.FACTIONS_ENABLED,"horde unchanged")
	Checkpoint.erase(game.checkpoint_path)
	game.queue_free()
	await process_frame
	print("Living environment: %d checks, %d failures" % [checks,failures])
	quit(0 if failures==0 else 1)
