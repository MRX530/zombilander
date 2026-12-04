extends RefCounted
const Rules = preload("res://scripts/rules.gd")
const BAT = 0
const AXE = 1
const CROSSBOW = 2
const NAMES = ["Bate","Hacha","Ballesta"]
var owned: Array[bool] = [true,false,false]
var selected: int = BAT
var bolts: int = 0
var loaded: bool = false
var reload_clock: float = 0.0

func craft(game) -> bool:
	if not game.can_build():
		return false
	var index = AXE if not owned[AXE] else CROSSBOW
	if owned[index]:
		game.notify("Todas las armas están fabricadas.")
		return false
	if index==CROSSBOW and game.wave<2:
		game.notify("Ballesta disponible desde la segunda oleada.")
		return false
	var wood_cost = 5 if index==AXE else 6
	var metal_cost = 4 if index==AXE else 6
	if game.wood<wood_cost or game.metal<metal_cost:
		game.notify("%s: %d madera y %d metal." % [NAMES[index],wood_cost,metal_cost])
		return false
	game.wood -= wood_cost
	game.metal -= metal_cost
	owned[index] = true
	game.survival.gain("craft",4)
	game.notify("%s fabricada. J: cambiar de arma." % NAMES[index])
	return true

func craft_ammo(game) -> bool:
	if not game.can_build():
		return false
	if not owned[CROSSBOW] or game.wood<2 or game.metal<1 or bolts>194:
		game.notify("Munición: ballesta, 2 madera, 1 metal y espacio.")
		return false
	game.wood -= 2
	game.metal -= 1
	bolts += 6
	game.notify("Fabricaste 6 virotes.")
	return true

func cycle(game) -> void:
	for i in range(1,4):
		var next = (selected+i)%3
		if owned[next]:
			game.cancel_melee()
			selected = next
			reload_clock = 0.0
			game.visual.set_weapon(selected)
			game.notify("Equipada: "+NAMES[selected])
			return

func start_reload(game) -> bool:
	if selected!=CROSSBOW or loaded or bolts<=0 or reload_clock>0.0:
		return false
	reload_clock = 1.25
	game.audio_feedback.play_effect("reload")
	return true

func step(delta: float) -> void:
	if reload_clock<=0.0:
		return
	reload_clock = maxf(0.0,reload_clock-delta)
	if reload_clock<=0.0 and bolts>0:
		bolts -= 1
		loaded = true

func take_shot() -> bool:
	if selected!=CROSSBOW or not loaded or reload_clock>0.0:
		return false
	loaded = false
	return true

func damage(bat_level: int) -> float:
	if selected==AXE:
		return 62.0+9.0*mini(bat_level,8)
	if selected==CROSSBOW:
		return 76.0+11.0*mini(bat_level,8)
	return Rules.bat_damage(bat_level)

func windup() -> float:
	return 0.18 if selected==AXE else (0.0 if selected==CROSSBOW else 0.10)

func melee_reach() -> float:
	return 2.05 if selected==AXE else 2.25

func interval(bat_level: int) -> float:
	if selected==AXE:
		return 0.95
	if selected==CROSSBOW:
		return 0.45
	return Rules.attack_interval(bat_level)

func status() -> String:
	if selected==CROSSBOW:
		return "%s %d/%d · %s" % [NAMES[selected],1 if loaded else 0,bolts,"Recarga" if reload_clock>0 else ("Lista" if loaded else "R")]
	return NAMES[selected]

func snapshot() -> Dictionary:
	return {"owned":owned.duplicate(),"selected":selected,"bolts":bolts,"loaded":loaded}

static func valid_snapshot(data) -> bool:
	if not data is Dictionary or not data.get("owned") is Array or data.owned.size()!=3:
		return false
	for value in data.owned:
		if not value is bool:
			return false
	if not data.owned[0] or not data.get("selected") is int or data.selected<0 or data.selected>2 or not data.owned[data.selected]:
		return false
	return data.get("bolts") is int and data.bolts>=0 and data.bolts<=200 and data.get("loaded") is bool and (not data.loaded or data.owned[2])

func restore(data: Dictionary) -> bool:
	if not valid_snapshot(data):
		return false
	owned.assign(data.owned)
	selected = data.selected
	bolts = data.bolts
	loaded = data.loaded
	reload_clock = 0.0
	return true
