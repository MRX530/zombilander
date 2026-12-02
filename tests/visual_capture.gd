extends SceneTree
const Checkpoint = preload("res://scripts/checkpoint.gd")
const Arena = preload("res://scripts/arena.gd")

func _initialize() -> void:
	call_deferred("run")

func capture(filename: String) -> bool:
	for i in range(5):
		await process_frame
	await RenderingServer.frame_post_draw
	var image = root.get_texture().get_image()
	if image==null or image.is_empty():
		return false
	return image.save_png("res://build/evidence/"+filename)==OK

func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build/evidence"))
	root.size = Vector2i(1280,720)
	var scene = load("res://scenes/arena.tscn") as PackedScene
	var game = scene.instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.checkpoint_path = "user://visual-capture.cfg"
	Checkpoint.erase(game.checkpoint_path)
	if not game.models_ready:
		quit(1)
		return
	game.start_game(1)
	game.player.position = Vector3(0,0,5)
	game.camera.position = game.player.position+Vector3(12,18,12)
	game.camera.look_at(game.player.position+Vector3(0,0.5,0))
	game.hud.refresh(game)
	game.district.apply_weather(0.5,true)
	var day_ok = await capture("01-day.png")
	game.remaining = 6.0
	game.player.position = Vector3(4,0,5)
	game.update_camera(0.0,true)
	game.district.apply_weather(0.5,true)
	game.hud.refresh(game)
	var dusk_ok = await capture("10-dusk.png")
	game.remaining = 90.0
	game.district.apply_weather(0.0,true)
	game.player.position = Vector3(-8,0,8)
	game.camera.position = game.player.position+Vector3(12,18,12)
	game.camera.look_at(game.player.position+Vector3(0,0.5,0))
	game.hud.refresh(game)
	var camp_ok = await capture("02-preparation.png")
	game.player.position = Vector3(-33,0,-21)
	game.update_camera(0.0,true)
	game.hud.refresh(game)
	var interior_ok = await capture("06-clinic.png")
	game.player.position = Vector3(-11,0,10)
	game.update_camera(0.0,true)
	var props_ok = await capture("07-roadside.png")
	game.player.position = Vector3(0,0,5)
	game.camera.position = game.player.position+Vector3(12,18,12)
	game.camera.look_at(game.player.position+Vector3(0,0.5,0))
	game.begin_night()
	for i in range(5):
		game.spawn_enemy()
		game.enemies[i]["node"].position = Vector3(-5.0+float(i)*2.4,0,1.8+float(i%2)*1.4)
	game.hud.refresh(game)
	game.district.apply_weather(0.5,true)
	var night_ok = await capture("03-night.png")
	game.player.position = Vector3(4,0,5)
	game.update_camera(0.0,true)
	game.district.apply_weather(0.5,true)
	var fire_ok = await capture("11-campfire.png")
	game.player.position = Vector3(0,0,5)
	game.update_camera(0.0,true)
	game.district.weather = 3
	game.district.apply_weather(0.0,true)
	var storm_ok = await capture("08-storm.png")
	root.size = Vector2i(1536,720)
	game.mobile_mode = true
	game.touch_controls.set_enabled(true)
	await process_frame
	game.touch_controls.layout()
	game.hud.refresh(game)
	var mobile_ok = await capture("04-mobile-combat.png")
	game.hud.toggle_map()
	game.hud.refresh(game)
	var clean_ok = await capture("09-mobile-no-map.png")
	game.hud.toggle_map()
	game.touch_controls.invoke("menu")
	var menu_ok = await capture("05-mobile-actions.png")
	Checkpoint.erase(game.checkpoint_path)
	print("Visual captures: ",day_ok," ",camp_ok," ",night_ok," ",mobile_ok," ",menu_ok," ",interior_ok," ",props_ok," ",storm_ok," ",clean_ok," ",dusk_ok," ",fire_ok)
	quit(0 if day_ok and camp_ok and night_ok and mobile_ok and menu_ok and interior_ok and props_ok and storm_ok and clean_ok and dusk_ok and fire_ok else 1)
