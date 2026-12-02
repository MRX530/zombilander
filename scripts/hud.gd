extends CanvasLayer

var game
var panel: PanelContainer
var resource_group: VBoxContainer
var phase_group: VBoxContainer
var hud_root: Control
var last_layout: Vector2 = Vector2.ZERO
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
var details_panel: PanelContainer
var details_text: Label
var details_open: bool = false
var map_enabled: bool = true
var context_panel: PanelContainer
var context_text: Label
var dodge_text: Label
const MiniMap = preload("res://scripts/minimap.gd")
const Rules = preload("res://scripts/rules.gd")
const Director = preload("res://scripts/wave_director.gd")
const Factions = preload("res://scripts/factions.gd")
const Survival = preload("res://scripts/survival.gd")
const Checkpoint = preload("res://scripts/checkpoint.gd")
var inventory_page: int = 0
var survival_open: bool = false
var options_open: bool = false
var options_page: int = 0
var menu_scroll: ScrollContainer
var objective: Label
var new_endless: bool = false

func setup(controller) -> void:
	game = controller
	var root = Control.new()
	hud_root = root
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
	panel.custom_minimum_size = Vector2(156,0)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(panel)
	panel.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	var content = VBoxContainer.new()
	content.add_theme_constant_override("separation",4)
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(content)
	var life_row = vitals_row(content)
	health_text = compact_label(life_row,12)
	health = make_bar(life_row,Color("#d47c70"),100.0)
	var energy_row = vitals_row(content)
	stamina_text = compact_label(energy_row,12)
	stamina_bar = make_bar(energy_row,Color("#dfc382"),100.0)
	var base_row = vitals_row(content)
	house_text = compact_label(base_row,12)
	house = make_bar(base_row,Color("#a1c49d"),150.0)
	resource_group = VBoxContainer.new()
	resource_group.mouse_filter = Control.MOUSE_FILTER_IGNORE
	resource_group.add_theme_constant_override("separation",2)
	root.add_child(resource_group)
	resources = compact_label(resource_group,12)
	resources.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	attack_text = compact_label(resource_group,12)
	attack_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	phase_group = VBoxContainer.new()
	phase_group.mouse_filter = Control.MOUSE_FILTER_IGNORE
	phase_group.add_theme_constant_override("separation",2)
	root.add_child(phase_group)
	stats = compact_label(phase_group,14,Color("#ead3a2"))
	info = compact_label(phase_group,12)
	objective = compact_label(phase_group,12,Color("#e6ce8e"))
	for label in [stats,info,objective]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.clip_text = true
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	# Detailed values remain available through the expanded status screen.
	social_text = compact_label(root,12)
	social_text.hide()
	dodge_text = compact_label(root,12)
	dodge_text.hide()
	# Messages and contextual controls are separate from vital statistics.
	message = Label.new()
	message.add_theme_font_size_override("font_size",15)
	message.add_theme_color_override("font_color",Color("#f2d0a2"))
	message.add_theme_color_override("font_outline_color",Color("#101712"))
	message.add_theme_constant_override("outline_size",6)
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(message)
	message.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	message.offset_left = -310
	message.offset_right = 310
	message.offset_top = -76
	message.offset_bottom = -48
	context_panel = PanelContainer.new()
	root.add_child(context_panel)
	context_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	context_panel.offset_left = -270
	context_panel.offset_right = 270
	context_panel.offset_top = -44
	context_panel.offset_bottom = -16
	context_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	context_panel.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	context_text = compact_label(context_panel,12)
	context_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	context_text.clip_text = true
	context_text.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	context_panel.hide()
	bench = context_text
	details_panel = PanelContainer.new()
	root.add_child(details_panel)
	details_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	details_panel.offset_left = -330
	details_panel.offset_right = -12
	details_panel.offset_top = -128
	details_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	details_text = compact_label(details_panel,13)
	details_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	details_panel.hide()
	minimap = MiniMap.new()
	root.add_child(minimap)
	minimap.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	minimap.offset_left = -120.0
	minimap.offset_right = -16.0
	minimap.offset_top = 16.0
	minimap.offset_bottom = 120.0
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
	menu_scroll = ScrollContainer.new()
	menu_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	menu_scroll.custom_minimum_size = Vector2(400,0)
	pad.add_child(menu_scroll)
	menu_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu_scroll.add_child(menu_box)
	root.resized.connect(on_hud_resize)
	set_game_hud(false)

func set_game_hud(value: bool) -> void:
	panel.visible = value
	resource_group.visible = value
	phase_group.visible = value
	minimap.visible = value and map_enabled
	message.visible = value
	if not value:
		context_panel.hide()
		details_panel.hide()

func on_hud_resize() -> void:
	if game!=null and game.touch_controls!=null and (game.phase==1 or game.phase==2):
		layout_hud(game)

func compact_label(parent: Control, font_size: int, color: Color = Color("#e3dfcc")) -> Label:
	var label = Label.new()
	label.add_theme_font_size_override("font_size",font_size)
	label.add_theme_color_override("font_color",color)
	label.add_theme_color_override("font_outline_color",Color("#101713"))
	label.add_theme_constant_override("outline_size",4)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label

func vitals_row(parent: Control) -> HBoxContainer:
	var row = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation",5)
	parent.add_child(row)
	return row

func make_bar(parent: Control,color: Color,maximum: float) -> ProgressBar:
	var bar = ProgressBar.new()
	bar.max_value = maximum
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(84,5)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fill = StyleBoxFlat.new()
	fill.bg_color = color
	fill.set_corner_radius_all(2)
	bar.add_theme_stylebox_override("fill",fill)
	var bg = StyleBoxFlat.new()
	bg.bg_color = Color(0.05,0.08,0.07,0.72)
	bg.set_corner_radius_all(2)
	bar.add_theme_stylebox_override("background",bg)
	parent.add_child(bar)
	return bar

func blocks_pointer(point: Vector2) -> bool:
	for control in [panel,resource_group,phase_group,minimap,details_panel,context_panel]:
		if control.visible and control.get_global_rect().has_point(point):
			return true
	return menu.visible

func toggle_details() -> void:
	details_open = not details_open
	details_panel.visible = details_open and not game.paused
	refresh(game)

func toggle_map() -> void:
	map_enabled = not map_enabled
	minimap.visible = map_enabled and (game.phase==1 or game.phase==2)
	layout_hud(game)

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
	menu_scroll.custom_minimum_size.y = minf(580.0,get_viewport().get_visible_rect().size.y-70.0)
	menu_scroll.scroll_vertical = 0
	for child in menu_box.get_children():
		menu_box.remove_child(child)
		child.queue_free()
	menu.show()

func heading(value: String, size: int = 24) -> void:
	var label = Label.new()
	label.text = value
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size",roundi(size*(1.15 if game.preferences.values.large_ui else 1.0)))
	menu_box.add_child(label)

func action(value: String, callback: Callable) -> void:
	var button = Button.new()
	button.text = value
	button.custom_minimum_size.y = (54 if survival_open or options_open else 64) if game.mobile_mode else 44
	if game.mobile_mode:
		button.add_theme_font_size_override("font_size",19 if survival_open else 22)
	button.pressed.connect(callback)
	menu_box.add_child(button)

func show_menu(best: int) -> void:
	options_open = false
	set_game_hud(false)
	clear_menu()
	heading("ZOMBILANDER",32)
	heading("MVP 1.3 · Diez niveles",17)
	heading("Récord: %d oleadas" % best,16)
	heading("Sobrevive diez noches y protege tu hogar.",15)
	if game.mobile_mode:
		heading("Dos joysticks · acciones táctiles",14)
	else:
		heading("WASD · Shift correr · Espacio esquivar",14)
		heading("I: inventario · M: mapa · C: aliados",13)
	if not OS.has_feature("mobile"):
		action("Controles táctiles: "+("activados" if game.mobile_mode else "desactivados"),func(): game.toggle_touch_preview())
	action("Ranura %d · %s" % [game.preferences.values.slot+1,"Guardada" if game.has_checkpoint() else "Vacía"],func(): game.select_slot((game.preferences.values.slot+1)%3))
	if game.has_checkpoint():
		var data = Checkpoint.read(game.checkpoint_path)
		action("Continuar · Día %d%s" % [data.wave," / Noche" if data.has("night") else ""],func(): game.resume_game())
		action("Nueva partida (reemplazar ranura)",func(): new_game_menu())
	else:
		action("Nueva partida",func(): new_game_menu())
	action("Cómo jugar",func(): show_help())
	action("Configuración",func(): open_options())
	if not OS.has_feature("ios"):
		action("Salir",func(): get_tree().quit())

func new_game_menu() -> void:
	clear_menu()
	heading("NUEVA PARTIDA")
	action("Modo: "+("Infinito" if new_endless else "Campaña · 10 noches"),func(): new_endless=not new_endless; new_game_menu())
	if game.has_checkpoint(): heading("La partida de esta ranura será reemplazada.",15)
	for i in range(3):
		var level = i
		action(["Fácil","Normal","Difícil"][level],func(): game.start_game(level,new_endless))
	action("Cancelar",func(): show_menu(game.best))

func show_help() -> void:
	clear_menu()
	heading("CÓMO JUGAR")
	heading("Día: recoge materiales caminando sobre ellos.",16)
	heading("Mesa: refuerza la casa y fabrica armas.",16)
	heading("Noche: elimina la horda y protege el refugio.",16)
	heading("El hambre y la sed se tratan en el inventario.",16)
	if game.mobile_mode:
		heading("Izquierda: mover · Derecha: apuntar/atacar",15)
		heading("Acción: fabricar, construir e interactuar",15)
	else:
		heading("WASD/flechas · ratón · clic · Shift · Espacio",15)
		heading("I inventario · E reforzar · F reparar · B fabricar",15)
		heading("L explorar · H construir · Y rotar · U cancelar",15)
		heading("J arma · R recargar · Enter iniciar noche",15)
	action("Volver",func(): close_options())

func confirm_night() -> void:
	if game.phase!=1 or game.paused: return
	game.set_paused(true)
	clear_menu()
	game.refresh_forecast()
	heading("NIVEL %d · %s" % [game.wave,game.wave_plan.title],21)
	heading("%d enemigos · %d grupos" % [game.wave_plan.kinds.size(),Director.group_count(game.wave_plan)],16)
	var forecast = compact_label(menu_box,15)
	forecast.text = Director.composition(game.wave_plan)
	forecast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	forecast.custom_minimum_size.x = 350
	heading("Recompensa: %d madera · %d metal" % [game.wave_plan.wood,game.wave_plan.metal],15)
	heading("Preparación restante: %d s" % ceili(game.remaining),15)
	action("Comenzar horda",func(): game.set_paused(false); game.begin_night())
	action("Seguir preparando",func(): game.set_paused(false))

func apply_accessibility() -> void:
	var strong = game.preferences.values.contrast
	for item in [stats,info,health_text,house_text,stamina_text,resources,attack_text,social_text,dodge_text]:
		item.add_theme_color_override("font_color",Color.WHITE if strong else Color("#e3dfcc"))

func open_options() -> void:
	options_open = true
	options_page = 0
	draw_options()

func change_option(key: String, choices: Array) -> void:
	var v = game.preferences.values
	v[key] = choices[(choices.find(v[key])+1)%choices.size()]
	game.preferences.apply(game)
	if not game.preferences.save_file(): game.notify("No se pudo guardar la configuración.")
	draw_options()

func option_button(label: String,key: String,choices: Array) -> void:
	action(label,func(): change_option(key,choices))

func draw_options() -> void:
	clear_menu()
	var v = game.preferences.values
	heading("CONFIGURACIÓN · "+str(options_page+1)+"/2")
	if options_page==0:
		option_button("Volumen: %d%%" % v.volume,"volume",[0,20,40,60,80,100])
		option_button("Gráficos: "+["Bajo","Equilibrado","Alto"][v.quality],"quality",[0,1,2])
		option_button("Límite FPS: %d" % v.fps,"fps",[30,60,120])
		option_button("Efectos reducidos: "+("Sí" if v.reduced_fx else "No"),"reduced_fx",[false,true])
		if not OS.has_feature("mobile"):
			option_button("Pantalla: "+("Completa" if v.window else "Ventana"),"window",[0,1])
	else:
		option_button("Texto grande: "+("Sí" if v.large_ui else "No"),"large_ui",[false,true])
		option_button("Contraste alto: "+("Sí" if v.contrast else "No"),"contrast",[false,true])
		option_button("Movimiento PC: "+("Flechas" if v.move_keys else "WASD"),"move_keys",[0,1])
		option_button("Joystick: "+["Suave","Normal","Rápido"][v.sensitivity],"sensitivity",[0,1,2])
		option_button("Autoataque: "+("Sí" if v.auto_attack else "No"),"auto_attack",[false,true])
		option_button("Joystick: "+("Libre" if v.floating else "Fijo"),"floating",[false,true])
	action("Página siguiente",func(): options_page=1-options_page; draw_options())
	action("Volver",func(): close_options())

func close_options() -> void:
	options_open = false
	if game.phase==0: show_menu(game.best)
	else: show_pause(true)

func show_game() -> void:
	menu.hide()
	set_game_hud(true)
	refresh(game)

func show_pause(value: bool) -> void:
	options_open = false
	survival_open = false
	if not value:
		survival_open = false
		menu.hide()
		refresh(game)
		return
	context_panel.hide()
	details_panel.hide()
	clear_menu()
	heading("PAUSA")
	action("Continuar",func(): game.set_paused(false))
	action("Inventario y base",func(): open_survival())
	action("Estado del refugio",func(): show_status())
	action("Cómo jugar",func(): show_help())
	action("Configuración",func(): open_options())
	action("Guardar y salir",func(): game.save_and_exit())
	action("Volver al menú (último guardado)",func(): game.restart())

func show_status() -> void:
	clear_menu()
	heading("ESTADO DEL REFUGIO")
	var lines = detail_lines(game)
	for line in lines:
		if not line.is_empty():
			var label = compact_label(menu_box,15)
			label.text = line
			label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	action("Volver",func(): show_pause(true))

func open_survival() -> void:
	if game.phase!=1 and game.phase!=2: return
	if not game.paused: game.set_paused(true)
	survival_open = true
	inventory_page = 0
	draw_survival()

func survival_do(key: String) -> void:
	var s = game.survival
	var ok = false
	match key:
		"food","water","medicine","cloth","fuel":
			ok = s.use(game,key)
		"craft_med":
			ok = s.craft(game,"medicine")
		"craft_armor":
			ok = s.craft(game,"armor")
		"craft_water":
			ok = s.craft(game,"water")
		"deposit","withdraw":
			if game.phase==1 and game.near_bench():
				ok = s.transfer(key=="deposit")>0
		"auto":
			s.auto_supply = not s.auto_supply
			ok = true
		"gate":
			ok = game.defenses.toggle_gate(game.player.position)
		"repair":
			ok = game.defenses.repair(game.player.position)
		"dismantle":
			ok = game.defenses.dismantle(game.player.position)
		_:
			if key.begins_with("job"):
				var index = int(key.right(1))
				s.jobs[index] = (s.jobs[index]+1)%Survival.JOBS.size()
				ok = true
			elif key.begins_with("build") and game.phase==1:
				game.set_paused(false)
				game.build_kind = int(key.right(1))
				game.notify("Selecciona un punto cercano para construir.")
				return
	game.notify("Acción realizada." if ok else "No disponible: revisa recursos, necesidades o ubicación.")
	draw_survival()

func survival_button(label: String,key: String) -> void:
	action(label,func(): survival_do(key))

func draw_survival() -> void:
	clear_menu()
	var s = game.survival
	heading(["MOCHILA","FABRICACIÓN Y BASE","CONSTRUCCIÓN","TRABAJOS"][inventory_page],25)
	if inventory_page==0:
		heading("Carga %d/24 · Vida %d · Armadura %d" % [s.carried(),ceili(game.player_hp),ceili(s.armor)],15)
		heading("Hambre %d · Sed %d · Fatiga %d" % [ceili(s.hunger),ceili(s.thirst),ceili(s.fatigue)],15)
		heading("Infección %d · Heridas %d" % [ceili(s.infection),ceili(s.wound)],15)
		survival_button("Comer (%d)" % s.pack.food,"food")
		survival_button("Beber (%d)" % s.pack.water,"water")
		survival_button("Medicina (%d) / curar" % s.pack.medicine,"medicine")
		survival_button("Vendar (%d tela)" % s.pack.cloth,"cloth")
		survival_button("Auto consumo: "+("Sí" if s.auto_supply else "No"),"auto")
	elif inventory_page==1:
		heading("Almacén · C%d A%d T%d M%d F%d" % [s.stock.food,s.stock.water,s.stock.cloth,s.stock.medicine,s.stock.fuel],15)
		heading("Combate %d · Fabricación %d · Recolección %d" % [s.level("combat"),s.level("craft"),s.level("gather")],15)
		survival_button("Depositar mochila","deposit")
		survival_button("Retirar suministros","withdraw")
		survival_button("Botiquín: 2 tela + 1 metal","craft_med")
		survival_button("Armadura: 2 tela + 3 metal","craft_armor")
		survival_button("Purificar agua: 1 combustible + 1 madera","craft_water")
		survival_button("Descansar: 1 combustible","fuel")
	elif inventory_page==2:
		heading("Defensas %d/16 · Selecciona terreno cercano" % game.defenses.entries.size(),15)
		survival_button("Cerca · 3 madera","build0")
		survival_button("Muro · 5 madera + 2 metal","build1")
		survival_button("Puerta · 4 madera + 1 metal","build2")
		survival_button("Abrir/cerrar puerta cercana","gate")
		survival_button("Reparar defensa · 2 madera","repair")
		survival_button("Desmontar defensa cercana","dismantle")
		action("Rotar próxima pieza",func(): game.build_axis=1-game.build_axis; draw_survival())
	else:
		heading("Trabajos diurnos con política autónoma",15)
		for i in range(game.companions.members.size()):
			survival_button("%s · %s" % [game.companions.members[i].name,Survival.JOBS[s.jobs[i]]],"job"+str(i))
	action("Página siguiente",func(): inventory_page=(inventory_page+1)%4; draw_survival())
	action("Volver al juego",func(): game.set_paused(false))

func show_victory() -> void:
	set_game_hud(false)
	clear_menu()
	heading("¡REFUGIO A SALVO!",30)
	heading("Sobreviviste las diez noches.",18)
	heading("%d bajas · %d encargos · %d colosos" % [game.kills,game.district.completed,game.bosses_defeated],16)
	heading("Casa: %d/%d · Aliados: %s" % [ceili(game.house_hp),ceili(game.house_max),game.companions.summary()],15)
	action("Continuar en modo infinito",func(): game.continue_endless())
	action("Volver al menú",func(): game.restart())

func show_defeat(wave: int,kills: int) -> void:
	set_game_hud(false)
	clear_menu()
	damage_overlay.color.a = 0.0
	heading("FIN DE PARTIDA",28)
	heading("El refugio fue destruido." if game.house_hp<=0 else "El superviviente ha caído.",16)
	heading("Oleada %d · %d bajas" % [wave,kills],18)
	action("Volver al menú",func(): game.restart())

func show_error(reason: String) -> void:
	set_game_hud(false)
	clear_menu()
	heading("Recursos no disponibles")
	var label = Label.new()
	label.text = reason
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 350
	menu_box.add_child(label)
	action("Salir",func(): get_tree().quit(1))

func layout_hud(state) -> void:
	var area = get_viewport().get_visible_rect().grow(-16.0)
	var mobile = state.mobile_mode and state.touch_controls!=null
	if mobile and state.touch_controls.safe.size.x>0.0:
		area = state.touch_controls.safe
	var large = state.preferences.values.large_ui
	var font_size = (16 if mobile else 12)+(3 if large else 0)
	var bar_width = (180.0 if mobile else 156.0)+(28.0 if large else 0.0)
	for label in [health_text,stamina_text,house_text]:
		label.add_theme_font_size_override("font_size",font_size)
		label.custom_minimum_size.x = 62 if mobile or large else 48
	for bar in [health,stamina_bar,house]:
		bar.custom_minimum_size.y = 7 if mobile or large else 5
	panel.custom_minimum_size.x = bar_width
	panel.position = area.position
	panel.reset_size()
	for label in [resources,attack_text,info,objective,context_text]:
		label.add_theme_font_size_override("font_size",font_size)
	stats.add_theme_font_size_override("font_size",font_size+2)
	var map_size = (118.0 if mobile else 104.0)+(12.0 if large else 0.0)
	minimap.size = Vector2.ONE*map_size
	minimap.position = Vector2(area.end.x-map_size,area.position.y)
	resource_group.reset_size()
	resource_group.position = Vector2(area.end.x-resource_group.size.x,area.position.y+(map_size+6.0 if map_enabled else 0.0))
	var top_clearance = 0.0
	if mobile:
		top_clearance = state.touch_controls.buttons.get("pause",Rect2()).size.y+7.0
	var center_width = minf(360.0,maxf(180.0,area.size.x-2.0*maxf(bar_width,resource_group.size.x)-28.0))
	phase_group.custom_minimum_size.x = center_width
	phase_group.reset_size()
	phase_group.position = Vector2(area.get_center().x-phase_group.size.x*0.5,area.position.y+top_clearance)
	var bottom = area.end.y
	var message_width = minf(area.size.x*(0.40 if mobile else 0.8),620.0)
	message.size = Vector2(message_width,28)
	message.position = Vector2(area.get_center().x-message_width*0.5,bottom-64.0)
	context_panel.size = Vector2(message_width,26)
	context_panel.position = Vector2(area.get_center().x-message_width*0.5,bottom-32.0)

func refresh(state) -> void:
	damage_overlay.color.a = clampf(float(state.player_invulnerability)*0.28,0.0,0.12)
	stats.text = "%s %d%s" % ["DÍA" if state.phase==1 else "NOCHE",state.wave,("/"+str(state.campaign_goal)) if state.campaign_goal>0 else ""]
	var seconds = maxi(0,ceili(state.remaining))
	info.text = "%02d:%02d" % [seconds/60,seconds%60] if state.phase==1 else state.wave_progress_text()
	objective.text = state.objective_text() if state.phase==1 else ""
	objective.visible = state.phase==1
	health_text.text = "Vida"
	health.value = state.player_hp
	house_text.text = "Casa"
	stamina_text.text = "Energía"
	stamina_bar.value = state.stamina
	house.max_value = state.house_max
	house.value = state.house_hp
	resources.text = "Madera %d · Metal %d\nComida %d · Agua %d" % [state.wood,state.metal,state.survival.pack.food,state.survival.pack.water]
	attack_text.visible = state.armory.selected==2
	attack_text.text = "Virotes %d%s" % [state.armory.bolts+int(state.armory.loaded)," · Recargando" if state.armory.reload_clock>0.0 else ""]
	social_text.hide()
	dodge_text.hide()
	var active = not state.paused and (state.phase==1 or state.phase==2)
	var near_event = is_instance_valid(state.district.event_node) and state.player.position.distance_to(state.district.event_node.position)<3.0
	context_panel.visible = active and state.phase==1 and (state.near_bench() or state.near_faction()>=0 or state.district.near_site(state.player.position)>=0 or near_event)
	if state.near_bench():
		context_text.text = "Mesa · Acción" if state.mobile_mode else "Mesa · E reforzar · F reparar · I inventario"
	elif state.near_faction()>=0:
		context_text.text = Factions.NAMES[state.near_faction()]+(" · Acción" if state.mobile_mode else " · %d comerciar" % (state.near_faction()+1))
	else:
		context_text.text = "Acción · Interactuar" if state.mobile_mode else "L · Interactuar"
	message.text = state.message if state.message_clock>0 else ""
	if message.text.is_empty() and (state.survival.hunger<25 or state.survival.thirst<25):
		message.text = "Necesitas comer o beber."
	message.visible = active and not message.text.is_empty()
	message.add_theme_font_size_override("font_size",20 if state.mobile_mode else 15)
	message.clip_text = true
	message.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	details_panel.visible = active and details_open
	if details_open:
		details_text.text = "\n".join(detail_lines(state))
	layout_hud(state)

func detail_lines(state) -> Array:
	var lines = ["Vida %d/100 · Casa %d/%d · Energía %d" % [ceili(state.player_hp),ceili(state.house_hp),ceili(state.house_max),ceili(state.stamina)],"Hambre %d · Sed %d · Bajas %d" % [ceili(state.survival.hunger),ceili(state.survival.thirst),state.kills],state.armory.status(),"ESTADO · "+String(state.wave_plan.get("title","")), "Clima: "+state.district.WEATHER[state.district.weather],state.district.mission_text(),"Evento: "+state.district.EVENTS[state.district.event],"Tab cerrar · M mapa · C política · V defender cursor","J arma · R recargar · T trampa · Enter noche\nEspacio esquivar (24 energía)","","MEJORAS EN LA MESA",
		"E: %d madera + 1 metal" % Rules.house_cost(state.house_level),
		"Q: %d metal · F: 2 madera" % Rules.bat_cost(state.bat_level),"B: fabricar · X: munición","G: reclutar · 5 madera + 3 metal","","FACCIONES"]
	for i in range(3):
		lines.append("%d %s (%d): %s" % [i+1,Factions.NAMES[i],state.factions.reputation[i],state.factions.offer_text(i)])
		lines.append("  "+state.factions.diplomacy_summary(i))
	lines.append(state.factions.last_event)
	lines.append("")
	lines.append("ALIADOS")
	for member in state.companions.members:
		lines.append("%s · %d%% · %s" % [member["name"],ceili(member["hp"]),member["action"]])
		lines.append("  %s · moral %d · lealtad %d" % [member["traits"].temperament,ceili(member["morale"]),ceili(member["loyalty"])])
	return lines
