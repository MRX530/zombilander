extends SceneTree

const Rules = preload("res://scripts/rules.gd")
const Director = preload("res://scripts/wave_director.gd")
const Checkpoint = preload("res://scripts/checkpoint.gd")
const Navigation = preload("res://scripts/navigation.gd")
const Factions = preload("res://scripts/factions.gd")
const Arena = preload("res://scripts/arena.gd")
const Armory = preload("res://scripts/armory.gd")
const Motion = preload("res://scripts/player_motion.gd")
const View = preload("res://scripts/player_view.gd")
const Geometry = preload("res://scripts/combat_geometry.gd")
const AINavigation = preload("res://scripts/ai_navigation.gd")
const EnemyBrain = preload("res://scripts/enemy_brain.gd")
const Traits = preload("res://scripts/npc_traits.gd")
var failures: int = 0
var checks: int = 0

func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error("FAIL: "+label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	check(AINavigation.build_mesh().get_polygon_count()>0,"district navigation polygons")
	check(Traits.retreat_threshold(Traits.profile(3),20)>Traits.retreat_threshold(Traits.profile(0),80),"personality affects retreat")
	check(AINavigation.move_safe(Vector3(0,0,2),Vector3(0,0,-8)).z> -0.1,"AI cannot tunnel through house")
	var motor = Motion.new()
	var velocity = motor.step(Vector3.FORWARD,false,0.016)
	check(velocity.length()>0.0 and velocity.length()<Motion.WALK_SPEED,"accelerated start")
	for i in range(30):
		motor.step(Vector3.FORWARD,true,0.016)
	check(is_equal_approx(motor.velocity.length(),Motion.RUN_SPEED),"sprint speed cap")
	for i in range(20):
		motor.step(Vector3.ZERO,false,0.016)
	check(motor.velocity.is_zero_approx(),"braking stops movement")
	check(not motor.start_dodge(Vector3.FORWARD,10),"dodge stamina gate")
	check(motor.start_dodge(Vector3.FORWARD,100),"dodge starts")
	check(not motor.start_dodge(Vector3.RIGHT,100),"dodge cooldown gate")
	check(is_equal_approx(motor.step(Vector3.ZERO,false,0.016).length(),Motion.DODGE_SPEED),"dodge speed")
	check(is_equal_approx(View.movement(Vector2.ONE).length(),1.0),"diagonal normalization")
	check(is_zero_approx(View.movement(Vector2(1,0)).dot(View.movement(Vector2(0,1)))),"movement orthogonal")
	var targets: Array[Vector3] = [Vector3(10,0,7),Vector3(10,0,9),Vector3(10,0,11)]
	check(Geometry.melee_targets(Vector3(10,0,10),Vector3.FORWARD,targets,2.0,0.28,3)==[1],"melee reach and facing")
	var blocked_targets: Array[Vector3] = [Vector3(-5,0,1.0)]
	check(Geometry.melee_targets(Vector3(-5,0,3.0),Vector3.FORWARD,blocked_targets,2.25,0.28,3).is_empty(),"bench blocks melee")
	var shot_positions: Array[Vector3] = [Vector3(10,0,4),Vector3(10,0,7)]
	var radii: Array[float] = [0.45,0.45]
	check(Geometry.first_hit(Vector3(10,0,10),Vector3.FORWARD,shot_positions,radii,13.0).index==1,"nearest ranged collision")
	var wall_targets: Array[Vector3] = [Vector3(0,0,-8)]
	check(Geometry.first_hit(Vector3(0,0,2),Vector3.FORWARD,wall_targets,radii,13.0).index==-1,"wall blocks ranged attack")
	check(Geometry.knockback(Vector3(-4,0,-3),Vector3(8,0,0)).x< -3.2,"knockback cannot tunnel through house")
	check(Navigation.segment_hits(Vector3(-10,0,-3),Vector3(10,0,-3),Vector3(0,0,-3),Vector2(3,2.5)),"long segment collision")
	check(not Navigation.blocked(Vector3(-10,0,10),Vector3(10,0,10)),"clear navigation line")
	var waypoint = Navigation.waypoint(Vector3(-9,0,-3),Vector3(9,0,-3))
	check(not Navigation.blocked(Vector3(-9,0,-3),waypoint) and waypoint!=Vector3(9,0,-3),"route around house")
	check(Rules.wave_count(1,1)==7,"first wave")
	check(Rules.wave_count(2,1)>Rules.wave_count(1,1),"progressive count")
	check(Rules.wave_count(1,2)>Rules.wave_count(1,0),"difficulty")
	check(Rules.wave_count(999,2)<=100,"cap")
	check(Rules.enemy_health(2,1)>Rules.enemy_health(1,1),"health")
	check(Rules.spawn_interval(100)>=0.48,"spawn interval")
	check(Rules.bat_damage(1)>Rules.bat_damage(0),"bat upgrade")
	check(Rules.bat_damage(0)>=Rules.enemy_health(1,1),"normal first wave one-hit")
	check(Rules.day_duration(1)>Rules.day_duration(2),"first day onboarding")
	check(Rules.stamina_after(10,true,1)==0,"stamina clamps")
	check(Rules.stamina_after(95,false,1)==100,"stamina recovery")
	check(Rules.enemy_kind(1,0.0)==0,"no special enemies in wave one")
	check(Rules.enemy_kind(2,0.1)==1,"runner introduced")
	check(Rules.enemy_kind(4,0.1)==2,"brute introduced")
	check(Rules.kind_speed(1)>Rules.kind_speed(0),"runner speed")
	check(Rules.kind_health(2)>Rules.kind_health(0),"brute health")
	check(Rules.enemy_windup(2)>Rules.enemy_windup(1),"brute windup")
	var boss_plan = Director.make_plan(5,1,123)
	check(boss_plan["kinds"].count(3)==1,"one boss in wave five")
	check(Director.make_plan(3,1,123)["event"]=="rush","rush event")
	check(Director.make_plan(4,1,123)["event"]=="siege","siege event")
	check(Director.make_plan(5,1,123)==boss_plan,"deterministic wave plan")
	var raid_plan = Director.make_plan(5,1,123,1,[1])
	check(raid_plan.kinds.count(4)==2 and raid_plan.kinds.count(3)==1,"faction raid does not replace boss")
	var sim = Factions.new()
	sim.advance_day(1,123)
	var faction_snapshot = sim.snapshot()
	sim.advance_day(1,456)
	check(sim.snapshot()==faction_snapshot,"faction day runs once")
	var sim_copy = Factions.new()
	check(sim_copy.restore(faction_snapshot) and sim_copy.snapshot()==faction_snapshot,"faction persistence")
	check(sim.bilateral(0,1)==sim.bilateral(1,0),"bilateral symmetry")
	for day in range(2,30):
		sim.advance_day(day,123)
	check(Factions.valid_snapshot(sim.snapshot()),"long faction simulation remains bounded")
	check(not sim.last_event.is_empty(),"autonomous diplomatic event")
	check(ResourceLoader.exists("res://assets/models/survivor.glb"),"real survivor GLB")
	check(ResourceLoader.exists("res://assets/models/zombie.glb"),"real zombie GLB")
	var scene = load("res://scenes/arena.tscn") as PackedScene
	if scene==null:
		check(false,"arena load")
		quit(1)
		return
	var game = scene.instantiate()
	root.add_child(game)
	await process_frame
	game.set_physics_process(false)
	check(game.models_ready,"character integration")
	if not game.models_ready:
		quit(1)
		return
	game.checkpoint_path = "user://smoke-checkpoint.cfg"
	Checkpoint.erase(game.checkpoint_path)
	game.start_game(1)
	check(game.has_checkpoint(),"new game checkpoint")
	check(game.phase==1,"day starts")
	check(game.pickups.size()==12,"resource budget")
	check(game.companions.members.size()==1,"starting companion")
	check(game.ai_navigation.region.navigation_mesh.get_polygon_count()>0,"navigation region installed")
	game.companions.set_rally(Vector3(8,0,8))
	game.companions.decide(game.companions.members[0],0)
	check(game.companions.policy==1 and game.companions.members[0]["action"]=="Defender","rally order")
	game.companions.policy = 4
	game.companions.decide(game.companions.members[0],0)
	check(game.companions.members[0]["action"]=="Patrullar","patrol order")
	game.companions.policy = 0
	check(game.faction_world.actors.size()==3,"physical faction camps")
	check(game.hud.minimap.visible,"minimap visible in game")
	game.hud.toggle_details()
	check(game.hud.details_panel.visible,"details opt in")
	game.hud.toggle_details()
	check(not game.hud.details_panel.visible,"details hidden by default")
	game.hud.toggle_map()
	check(not game.hud.minimap.visible,"minimap can hide")
	game.hud.toggle_map()
	var screen = game.get_viewport().get_visible_rect().get_center()+Vector2(100,-65)
	game.update_camera(0.0,true)
	check(game.camera.unproject_position(game.aim_at_screen(screen)).distance_to(screen)<0.5,"screen to world to screen aiming")
	var direction_before = game.movement_direction(Vector2(0,1))
	var aim_before = game.aim_at_screen(screen)-game.player.position
	game.player.position += Vector3(5,0,2)
	game.update_camera(0.0,true)
	check(direction_before.is_equal_approx(game.movement_direction(Vector2(0,1))),"fixed movement axes")
	check(aim_before.is_equal_approx(game.aim_at_screen(screen)-game.player.position),"aim follows camera without drift")
	game.player.position = Vector3(0,0,4)
	game.update_camera(0.0,true)
	game.companions.policy = 3
	game.companions.decide(game.companions.members[0],0)
	check(game.companions.members[0]["action"]=="Seguir","follow policy")
	check(game.save_checkpoint(),"follow policy persists")
	game.companions.policy = 0
	var energy = game.stamina
	check(game.try_dodge(Vector3.RIGHT),"player dodge integration")
	check(is_equal_approx(game.stamina,energy-Motion.DODGE_COST),"dodge consumes stamina")
	game.motion.reset()
	game.stamina = 100.0
	game.companions.members[0]["hp"] = 20.0
	game.companions.decide(game.companions.members[0],0)
	check(game.companions.members[0]["action"]=="Retirarse","injured ally retreats")
	game.companions.members[0]["hp"] = 100.0
	game.wood = 20
	game.metal = 20
	game.player.position = Vector3(12,0,12)
	check(not game.upgrade_house(),"remote upgrade rejected")
	check(game.place_trap(),"place trap")
	check(game.wood==17 and game.metal==19,"trap cost")
	check(not game.place_trap(),"overlapping trap rejected")
	game.player.position = Vector3(-5,0,2)
	check(game.upgrade_house(),"workbench house upgrade")
	check(game.house_max==195,"house durability")
	check(game.upgrade_bat(),"workbench bat upgrade")
	game.house_hp = 50
	check(game.repair_house(),"repair")
	check(game.house_hp==85,"repair amount")
	game.wood = 20
	game.metal = 20
	game.player.position = Arena.OUTPOSTS[0]
	check(game.near_faction()==0 and game.can_trade(0),"trade at physical camp")
	check(game.factions.trade(game,0),"faction trade")
	game.player.position = Vector3(-5,0,2)
	check(game.factions.reputation[0]==15 and game.factions.reputation[1]==-10,"trade affects rivals")
	check(not game.factions.trade(game,1),"one deal per day")
	game.factions.reputation[0] = 30
	check(game.recruit_ally(),"ally recruitment")
	check(game.companions.members.size()==2,"recruit added")
	for ally in game.companions.members:
		ally["node"].position = Vector3(-10,0,-10)
	check(game.armory.craft(game),"craft axe")
	game.armory.cycle(game)
	check(game.armory.selected==Armory.AXE and game.armory.damage(0)>Rules.bat_damage(0),"axe equipment and damage")
	game.armory.cycle(game)
	check(game.armory.selected==Armory.BAT,"cycle to bat")
	check(not game.armory.craft(game),"crossbow locked wave one")
	game.companions.members[0]["experience"] = 12.0
	check(game.save_checkpoint(),"day checkpoint write")
	var saved = Checkpoint.read(game.checkpoint_path)
	check(saved.get("wood")==game.wood and saved.get("members",[]).size()==2,"checkpoint captures economy and roster")
	check(saved.members[0].personality.experience==12.0,"personality saved")
	var invalid = saved.duplicate(true)
	invalid["wave"] = -1
	check(not Checkpoint.valid(invalid),"reject invalid checkpoint")
	game.player.position = Vector3(-5,0,5)
	game.begin_night()
	check(not game.save_checkpoint(),"night checkpoint blocked")
	check(game.pending==7,"night pending")
	game.spawn_enemy()
	check(game.enemies.size()==1,"zombie spawned")
	if game.enemies.size()==1:
		var enemy = game.enemies[0]
		enemy["node"].position = game.player.position+Vector3(0,0,-1.2)
		game.player.rotation = Vector3.ZERO
		enemy["hp"] = 1
		game.attack_clock = 0
		game.attack()
		game.tick_melee(0.2)
		check(game.enemies.is_empty(),"bat combat and removal")
	game.spawn_enemy()
	if game.enemies.size()==1:
		game.enemies[0]["node"].position = game.traps[0]["node"].position
		game.enemies[0]["hp"] = 1
		game.update_traps()
		check(game.enemies.is_empty(),"trap combat")
		check(game.traps[0]["charges"]==2,"trap charge consumed")
		game.spawn_enemy()
		game.enemies[0]["node"].position = game.traps[0]["node"].position
		game.update_traps(0.1)
		check(game.traps[0]["charges"]==2,"trap cooldown prevents immediate repeat")
		game.enemies[0]["node"].queue_free()
		game.enemies.clear()
	game.spawn_enemy()
	if game.enemies.size()==1:
		var enemy = game.enemies[0]
		game.player.position = Vector3(10,0,10)
		enemy["node"].position = Vector3(10,0,11)
		enemy["cooldown"] = 0.0
		var hp_before = game.player_hp
		game.update_enemies(0.01)
		check(enemy["windup"]>0 and game.player_hp==hp_before,"attack telegraph before damage")
		game.player.position = Vector3(10,0,14)
		game.update_enemies(1.0)
		check(game.player_hp==hp_before,"moving away dodges attack")
		game.player.position = Vector3(10,0,10)
		enemy["cooldown"] = 0.0
		game.update_enemies(0.01)
		game.update_enemies(1.0)
		check(game.player_hp<hp_before,"attack lands when not dodged")
		enemy["node"].queue_free()
		game.enemies.clear()
	check(not game.upgrade_house(),"night upgrade blocked")
	check(not game.place_trap(),"night trap blocked")
	game.pending = 0
	game.finish_wave()
	check(game.wave==2 and game.phase==1,"next day")
	var resumed = scene.instantiate()
	root.add_child(resumed)
	resumed.set_physics_process(false)
	resumed.checkpoint_path = game.checkpoint_path
	check(resumed.resume_game(),"checkpoint resume")
	check(resumed.wave==game.wave and resumed.wood==game.wood and resumed.companions.members.size()==2,"checkpoint restores state")
	check(resumed.armory.owned[Armory.AXE],"checkpoint restores weapon")
	check(resumed.companions.members[0]["experience"]==12.0,"personality restored")
	resumed.wood = 30
	resumed.metal = 30
	resumed.player.position = Vector3(-5,0,2)
	check(resumed.armory.craft(resumed),"craft crossbow in wave two")
	check(resumed.armory.craft_ammo(resumed),"craft ammunition")
	resumed.armory.cycle(resumed)
	resumed.armory.cycle(resumed)
	check(resumed.armory.start_reload(resumed),"reload starts")
	resumed.armory.step(2.0)
	check(resumed.armory.loaded and resumed.armory.bolts==5,"reload consumes ammunition")
	resumed.player.position = Vector3(10,0,10)
	resumed.player.rotation = Vector3.ZERO
	resumed.begin_night()
	resumed.spawn_enemy()
	resumed.enemies[0]["node"].position = Vector3(10,0,3)
	resumed.enemies[0]["hp"] = 1
	resumed.attack_clock = 0.0
	resumed.attack()
	check(resumed.enemies.is_empty() and not resumed.armory.loaded,"ranged hit and ammunition consumption")
	resumed.queue_free()
	game.attack_buffer = 0.15
	game.set_paused(true)
	check(game.paused and game.attack_buffer==0.0 and game.attack_release_required,"pause clears attack input")
	game.set_paused(false)
	game.defeat()
	check(game.phase==3,"defeat")
	check(not game.has_checkpoint(),"defeat clears checkpoint")
	print("Alpha smoke: %d checks, %d failures" % [checks,failures])
	game.queue_free()
	await process_frame
	quit(0 if failures==0 else 1)
