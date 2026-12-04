extends RefCounted
const PATH = "user://preferences.cfg"
const DEFAULTS = {"volume":80,"quality":1,"fps":60,"large_ui":false,"contrast":false,"reduced_fx":false,"auto_attack":true,"floating":true,"sensitivity":1,"move_keys":0,"window":0,"slot":0}
var values: Dictionary = DEFAULTS.duplicate()

func load_file(path: String = PATH) -> void:
	values = DEFAULTS.duplicate()
	var cfg = ConfigFile.new()
	if cfg.load(path)!=OK: return
	for key in DEFAULTS:
		var value = cfg.get_value("options",key,DEFAULTS[key])
		if DEFAULTS[key] is bool:
			if value is bool: values[key] = value
		elif value is int:
			match key:
				"volume": values[key] = clampi(value,0,100)
				"fps": values[key] = value if value in [30,60,120] else 60
				"quality","sensitivity","slot": values[key] = clampi(value,0,2)
				"window","move_keys": values[key] = clampi(value,0,1)

func save_file(path: String = PATH) -> bool:
	var cfg = ConfigFile.new()
	for key in DEFAULTS: cfg.set_value("options",key,values[key])
	return cfg.save(path)==OK

func slot_path() -> String:
	return slot_filename(values.slot)

static func slot_filename(index: int) -> String:
	return "user://checkpoint.cfg" if index==0 else "user://checkpoint-%d.cfg" % (index+1)

func toggle(key: String) -> void:
	if values.get(key) is bool: values[key] = not values[key]

func apply(game) -> void:
	var value = float(values.volume)/100.0
	AudioServer.set_bus_volume_db(0,linear_to_db(maxf(value,0.0001)))
	AudioServer.set_bus_mute(0,value<=0.0)
	Engine.max_fps = int(values.fps)
	if not OS.has_feature("mobile") and DisplayServer.get_name()!="headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if values.window==1 else DisplayServer.WINDOW_MODE_WINDOWED)
	game.arena.light.shadow_enabled = values.quality>0
	game.arena.light.directional_shadow_max_distance = 24.0 if values.quality==1 or OS.has_feature("mobile") else 50.0
	game.arena.porch_light.shadow_enabled = values.quality==2 and not OS.has_feature("mobile")
	game.arena.environment.adjustment_contrast = 1.20 if values.contrast else 1.06
	game.combat_fx.enabled = not values.reduced_fx and values.quality>0
	game.district.weather_particles = values.quality>0 and not values.reduced_fx
	game.arena.living.set_reduced(values.reduced_fx or values.quality==0)
	game.touch_controls.auto_attack = values.auto_attack
	game.touch_controls.floating_sticks = values.floating
	game.touch_controls.sensitivity = [0.80,1.0,1.25][values.sensitivity]
	game.hud.apply_accessibility()
