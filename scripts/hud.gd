extends CanvasLayer

var game
var panel: PanelContainer
var menu: CenterContainer
var menu_box: VBoxContainer
var stats: Label
var resources: Label
var info: Label
var message: Label
var health: ProgressBar
var house: ProgressBar
var bench: Label
var stamina_bar: ProgressBar
var health_text: Label
var house_text: Label
var stamina_text: Label
var attack_text: Label
var social_text: Label
var damage_overlay: ColorRect
var minimap: Control
const MiniMap = preload("res://scripts/minimap.gd")
const Rules = preload("res://scripts/rules.gd")
const Factions = preload("res://scripts/factions.gd")

func setup(controller) -> void:
	game = controller
	var root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	root.theme = make_theme()
	damage_overlay = ColorRect.new()
	root.add_child(damage_overlay)
	damage_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	damage_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	damage_overlay.color = Color(0.85,0.07,0.04,0.0)
	panel = PanelContainer.new()
	panel.position = Vector2(16,16)
	panel.custom_minimum_size = Vector2(340,0)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(panel)
	var margin = MarginContainer.new()
	for side in ["left","right","top","bottom"]:
		margin.add_theme_constant_override("margin_"+side,12)
	panel.add_child(margin)
	var content = VBoxContainer.new()
	margin.add_child(content)
	stats = Label.new()
	stats.add_theme_font_size_override("font_size",19)
	stats.add_theme_color_override("font_color",Color("#ead3a2"))
	content.add_child(stats)
	health_text = Label.new()
	content.add_child(health_text)
	health = ProgressBar.new()
	health.max_value = 100
	health.custom_minimum_size.y = 22
	content.add_child(health)
	house_text = Label.new()
	content.add_child(house_text)
	house = ProgressBar.new()
	house.custom_minimum_size.y = 22
	content.add_child(house)
	stamina_text = Label.new()
	content.add_child(stamina_text)
	stamina_bar = ProgressBar.new()
	stamina_bar.max_value = 100
	stamina_bar.custom_minimum_size.y = 15
	content.add_child(stamina_bar)
	for bar in [health,house,stamina_bar]:
		bar.show_percentage = false
		var fill = StyleBoxFlat.new()
		fill.bg_color = Color("#ad514b") if bar == health else (Color("#799b6c") if bar == house else Color("#c7ac64"))
		bar.add_theme_stylebox_override("fill",fill)
	attack_text = Label.new()
	content.add_child(attack_text)
	social_text = Label.new()
	content.add_child(social_text)
	resources = Label.new()
	content.add_child(resources)
	info = Label.new()
	content.add_child(info)
	message = Label.new()
	message.add_theme_color_override("font_color",Color("#e5bd80"))
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(message)
	bench = Label.new()
	content.add_child(bench)
	var controls = Label.new()
	controls.text = "WASD · Shift: correr · Clic: atacar · Esc"
	content.add_child(controls)
	for child in content.get_children():
		if child is Control:
			child.mouse_filter = Control.MOUSE_FILTER_IGNORE
	minimap = MiniMap.new()
	root.add_child(minimap)
	minimap.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	minimap.offset_left = -210.0
	minimap.offset_right = -16.0
	minimap.offset_top = 16.0
	minimap.offset_bottom = 210.0
	minimap.setup(game)
	minimap.hide()
	menu = CenterContainer.new()
	root.add_child(menu)
	menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var card = PanelContainer.new()
	card.custom_minimum_size = Vector2(390,0)
	menu.add_child(card)
	var pad = MarginContainer.new()
	for side in ["left","right","top","bottom"]:
		pad.add_theme_constant_override("margin_"+side,24)
	card.add_child(pad)
	menu_box = VBoxContainer.new()
	menu_box.add_theme_constant_override("separation",12)
	pad.add_child(menu_box)

func style(fill: Color,outline: Color,radius: int) -> StyleBoxFlat:
	var value = StyleBoxFlat.new()
	value.bg_color = fill
	value.border_color = outline
	value.set_border_width_all(1)
	value.set_corner_radius_all(radius)
	value.content_margin_left = 8
	value.content_margin_right = 8
	value.content_margin_top = 4
	value.content_margin_bottom = 4
	return value

func make_theme() -> Theme:
	var theme = Theme.new()
	theme.default_font_size = 15
	theme.set_color("font_color","Label",Color("#e3dfcc"))
	theme.set_color("font_color","Button",Color("#e3dfcc"))
	theme.set_color("font_hover_color","Button",Color("#fff4db"))
	theme.set_stylebox("panel","PanelContainer",style(Color(0.07,0.09,0.085,0.94),Color("#596c60"),7))
	theme.set_stylebox("normal","Button",style(Color("#25362e"),Color("#526659"),5))
	theme.set_stylebox("hover","Button",style(Color("#405446"),Color("#b1c092"),5))
	theme.set_stylebox("pressed","Button",style(Color("#1d2924"),Color("#a3b586"),5))
	theme.set_stylebox("focus","Button",style(Color(0,0,0,0),Color("#d7c18d"),5))
	theme.set_stylebox("background","ProgressBar",style(Color("#1a2421"),Color("#48564c"),4))
	return theme

func clear_menu() -> void:
	for child in menu_box.get_children():
		menu_box.remove_child(child)
		child.queue_free()
	menu.show()

func heading(value: String, size: int = 24) -> void:
	var label = Label.new()
	label.text = value
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size",size)
	menu_box.add_child(label)

func action(value: String, callback: Callable) -> void:
	var button = Button.new()
	button.text = value
	button.custom_minimum_size.y = 44
	button.pressed.connect(callback)
	menu_box.add_child(button)

func show_menu(best: int) -> void:
	panel.hide()
	minimap.hide()
	clear_menu()
	heading("ZOMBILANDER",32)
	heading("ALPHA 0.5 · Defiende tu hogar",17)
	heading("Récord: %d oleadas" % best,16)
	heading("Recoge materiales de día. Defiende de noche.",15)
	heading("WASD · Shift · Clic · Rueda: zoom",14)
	if game.has_checkpoint():
		action("Continuar partida guardada",func(): game.resume_game())
	action("Nueva partida · Fácil",func(): game.start_game(0))
	action("Nueva partida · Normal",func(): game.start_game(1))
	action("Nueva partida · Difícil",func(): game.start_game(2))
	action("Salir",func(): get_tree().quit())

func show_game() -> void:
	menu.hide()
	panel.show()
	minimap.show()
	refresh(game)

func show_pause(value: bool) -> void:
	if not value:
		menu.hide()
		return
	clear_menu()
	heading("PAUSA")
	action("Continuar",func(): game.set_paused(false))
	if game.phase == 1:
		action("Guardar y salir",func(): game.save_and_exit())
	action("Volver al menú (último guardado)",func(): game.restart())

func show_defeat(wave: int,kills: int) -> void:
	clear_menu()
	damage_overlay.color.a = 0.0
	heading("FIN DE PARTIDA",28)
	heading("Oleada %d · %d bajas" % [wave,kills],18)
	action("Volver al menú",func(): game.restart())

func show_error(reason: String) -> void:
	panel.hide()
	minimap.hide()
	clear_menu()
	heading("Recursos no disponibles")
	var label = Label.new()
	label.text = reason
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 350
	menu_box.add_child(label)
	action("Salir",func(): get_tree().quit(1))

func refresh(state) -> void:
	damage_overlay.color.a = clampf(float(state.player_invulnerability)*0.36,0.0,0.16)
	stats.text = "OLEADA %d · %s" % [state.wave,"DÍA" if state.phase==1 else "NOCHE"]
	health_text.text = "SUPERVIVIENTE  %d / 100" % ceili(state.player_hp)
	health.value = state.player_hp
	house_text.text = "CASA  %d / %d" % [ceili(state.house_hp),ceili(state.house_max)]
	stamina_text.text = "RESISTENCIA  %d%%" % ceili(state.stamina)
	stamina_bar.value = state.stamina
	attack_text.text = state.armory.status()+" [J]" + (" · Recuperando" if state.attack_clock>0 and state.armory.selected!=2 else "")
	house.max_value = state.house_max
	house.value = state.house_hp
	resources.text = "Madera %d   Metal %d   Bajas %d" % [state.wood,state.metal,state.kills]
	info.text = "Noche en %ds [Enter]" % ceili(state.remaining) if state.phase==1 else "Enemigos: %d" % (state.pending+state.enemies.size())
	info.text += "\n"+String(state.wave_plan.get("title",""))
	social_text.text = "Grupo: "+state.companions.summary()+" [C]"
	if state.phase==1:
		var nearby = state.near_faction()
		if state.near_bench():
			for i in range(3):
				social_text.text += "\n%d: %s (%d) · %s" % [i+1,Factions.NAMES[i],state.factions.reputation[i],state.factions.offer_text(i)]
			social_text.text += "\nG: reclutar (5 madera, 3 metal)"
		elif nearby>=0:
			var stock = state.factions.groups[nearby]
			social_text.text += "\n%s · %s · Rep. %d\nStock: Madera %d / Metal %d\n%d: %s" % [Factions.NAMES[nearby],stock.action,state.factions.reputation[nearby],stock.wood,stock.metal,nearby+1,state.factions.offer_text(nearby)]
		else:
			social_text.text += "\nExplora los 3 campamentos o usa la radio de la mesa."
	message.text = state.message if state.message_clock>0 else ""
	if state.phase == 1:
		bench.text = "T: trampa (3 madera, 1 metal) · %d/8" % state.traps.size()
		if state.near_bench():
			bench.text += "\nE: reforzar (%d madera, 1 metal)\nQ: bate (%d metal) · F: reparar (2 madera)\nB: fabricar arma · X: munición" % [Rules.house_cost(state.house_level),Rules.bat_cost(state.bat_level)]
		else:
			bench.text += "\nVe a la mesa para mejorar o reparar"
	else:
		bench.text = "Casa Nv. %d · Bate Nv. %d · Trampas %d" % [state.house_level,state.bat_level,state.traps.size()]
