extends SceneTree
const Checkpoint = preload("res://scripts/checkpoint.gd")
const Art = preload("res://scripts/art_materials.gd")
var checks = 0
var failures = 0
func check(value: bool,label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error("FAIL: "+label)
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var game = load("res://scenes/arena.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.checkpoint_path = "user://av-test.cfg"
	Checkpoint.erase(game.checkpoint_path)
	game.start_game(1)
	await process_frame
	var mat = Art.surface("wood",Color.WHITE)
	var second = Art.surface("wood",Color.GRAY)
	check(mat.albedo_texture!=null and mat.normal_texture!=null,"surface textures")
	check(mat.albedo_texture==second.albedo_texture,"shared texture cache")
	check(game.arena.detail.vehicles.size()==3 and game.arena.detail.pieces>30,"roadside model geometry")
	check(game.arena.environment.adjustment_enabled,"color grade configured")
	check(game.audio_feedback.spatial.size()==8,"bounded spatial voices")
	check(game.audio_feedback.wind.stream.loop_mode==AudioStreamWAV.LOOP_FORWARD,"ambient loop")
	game.audio_feedback.ambience(true,3,1.0)
	check(game.audio_feedback.rain.volume_db> -35.0,"storm audio")
	game.set_paused(true)
	check(game.audio_feedback.paused and (game.audio_feedback.wind.stream_paused if game.audio_feedback.playback_enabled else not game.audio_feedback.wind.playing),"pause freezes audio; headless does not mix sound")
	var audio_cursor: int = game.audio_feedback.cursor
	game.audio_feedback.play_effect("hit")
	check(game.audio_feedback.cursor==audio_cursor,"no new one-shots while paused")
	game.set_paused(false)
	game.begin_night()
	game.spawn_enemy()
	var enemy = game.enemies[0]
	enemy.node.position = Vector3(10,0,10)
	game.damage_enemy(0,10000.0,Vector3.ZERO)
	check(game.enemies.is_empty() and game.combat_fx.corpses.size()==1,"dead enemies removed from combat")
	check(game.combat_fx.effects.size()>0,"impact effects")
	for i in range(40):
		game.combat_fx.burst(Vector3.ZERO,Color.WHITE)
	check(game.combat_fx.effects.size()<=32,"bounded particles")
	game.combat_fx.step(6.0)
	check(game.combat_fx.effects.is_empty() and game.combat_fx.corpses.is_empty(),"visual effects cleaned up")
	Checkpoint.erase(game.checkpoint_path)
	game.queue_free()
	await process_frame
	print("Audiovisual integration: %d checks, %d failures" % [checks,failures])
	quit(0 if failures==0 else 1)
