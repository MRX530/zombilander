extends Control
signal action_requested(action: String)
signal quality_requested(value: int)
signal diagnostic_requested
var diagnostic_button: Button
var streaming_status: Label
var zone_status: Label
const NOISE_LABELS := {"step":"pasos","run":"carrera","inside":"pasos dentro","engine_idle":"motor",
	"engine":"motor en marcha","horn":"claxon","melee":"combate","door":"puerta",
	"door_force":"puerta forzada","inside_loot":"saqueo interior","loot":"saqueo","build":"trabajo"}
var diagnostic_status: Label
var diagnostic_copy: Button
var diagnostic_report: TextEdit
var diagnostic_banner: Label
var quality_selector: OptionButton
var quality_label: Label
var summary: Label
var context_label: Label
var bag: VBoxContainer
var bag_scroll: ScrollContainer
var hud_column: VBoxContainer
var header_text: VBoxContainer
var bag_label: Label
var storage_item: OptionButton
var loot_item: OptionButton
var camp_actions: VBoxContainer
var mobile_mode: bool = false
var toggle: Button
const LocalMap = preload("res://scripts/open_world/survival/local_minimap.gd")
var minimap: LocalMap
var map_panel: VBoxContainer
var vitals: Dictionary = {}
var vital_labels: Dictionary = {}
var quick_bar: HBoxContainer
var quick_buttons: Dictionary = {}
var weapon_label: Label
var hud_status: Label
var bag_sections: OptionButton
var bag_category: int = 0
var camp_available: bool = false
const BAG_CATEGORIES = ["Inventario y salud","Recursos y equipo","Fabricación","Refugio","Interacción","Opciones"]
const ICONS = {
	"rest":preload("res://assets/ui/open_world/rest.svg"),
	"save":preload("res://assets/ui/open_world/save.svg"),
	"load":preload("res://assets/ui/open_world/load.svg"),
	"loot":preload("res://assets/ui/open_world/loot.svg")
}

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var root = VBoxContainer.new()
	hud_column = root
	root.position = Vector2(12,12)
	root.add_theme_constant_override("separation",6)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var header = PanelContainer.new()
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_theme_stylebox_override("panel",panel_style(Color(0.08,0.11,0.095,0.86)))
	root.add_child(header)
	header_text = VBoxContainer.new()
	header_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header_text.add_theme_constant_override("separation",4)
	header.add_child(header_text)
	summary = Label.new()
	summary.mouse_filter = Control.MOUSE_FILTER_IGNORE
	summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	summary.add_theme_color_override("font_color",Color("#d7d4bc"))
	header_text.add_child(summary)
	summary.hide()
	for entry in [["hp","Vida",Color("#a9504a")],["stamina","Energía",Color("#b8a66b")],["food","Saciedad",Color("#9aa879")],["water","Hidratación",Color("#739eae")],["rest","Descanso",Color("#9691ab")]]:
		add_vital(entry[0],entry[1],entry[2])
	add_vital("noise","Ruido",Color("#bd905b"))
	vitals.noise.max_value = 55.0
	vital_labels.noise.custom_minimum_size.x = 64
	refresh_noise({})
	context_label = Label.new()
	context_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	context_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	context_label.add_theme_color_override("font_color",Color("#c0c7b6"))
	header_text.add_child(context_label)
	toggle = Button.new()
	toggle.text = "" if mobile_mode else "Mochila [I]"
	toggle.icon = preload("res://assets/ui/open_world/bag.svg")
	toggle.expand_icon = false
	toggle.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER if mobile_mode else HORIZONTAL_ALIGNMENT_LEFT
	toggle.custom_minimum_size = Vector2(62,56) if mobile_mode else Vector2(148,40)
	toggle.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	toggle.focus_mode = Control.FOCUS_NONE if not mobile_mode else Control.FOCUS_ALL
	toggle.tooltip_text = "Mochila"
	toggle.add_theme_constant_override("icon_max_width",24)
	toggle.add_theme_constant_override("h_separation",8)
	toggle.add_theme_stylebox_override("normal",panel_style(Color(0.10,0.14,0.12,0.90)))
	toggle.add_theme_stylebox_override("hover",panel_style(Color(0.18,0.23,0.18,0.95)))
	toggle.add_theme_stylebox_override("pressed",panel_style(Color(0.25,0.28,0.20,0.95)))
	toggle.pressed.connect(toggle_bag)
	root.add_child(toggle)
	zone_status = Label.new()
	zone_status.hide()
	header_text.add_child(zone_status)
	streaming_status = Label.new()
	streaming_status.text = "Cargando terreno…"
	streaming_status.hide()
	root.add_child(streaming_status)
	diagnostic_banner = Label.new()
	diagnostic_banner.hide()
	root.add_child(diagnostic_banner)
	bag = VBoxContainer.new()
	var scroll = ScrollContainer.new()
	bag_scroll = scroll
	scroll.custom_minimum_size = Vector2(0,100)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.follow_focus = true
	scroll.add_theme_stylebox_override("panel",panel_style(Color(0.075,0.10,0.09,0.96)))
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	scroll.add_child(bag)
	bag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bag.visibility_changed.connect(func(): scroll.visible = bag.visible)
	bag.visible = false
	scroll.visible = false
	bag_sections = OptionButton.new()
	for category in BAG_CATEGORIES: bag_sections.add_item(category)
	bag_sections.custom_minimum_size.y = 32
	bag.add_child(bag_sections)
	bag_sections.item_selected.connect(select_bag_category)
	bag_label = Label.new()
	bag_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bag.add_child(bag_label)
	bag_label.set_meta("category",0)
	loot_item = OptionButton.new()
	var item_names = {"food":"Comida","water":"Agua","wood":"Madera","scrap":"Chatarra","cloth":"Tela","herbs":"Hierbas","antiseptic":"Desinfectante","dirty_water":"Agua sucia","seeds":"Semillas","fuel":"Combustible"}
	for item in item_names:
		loot_item.add_item(item_names[item])
		loot_item.set_item_metadata(loot_item.item_count-1,item)
	bag.add_child(loot_item)
	loot_item.set_meta("category",1)
	var loot_selected = Button.new()
	loot_selected.text = "Recoger recurso seleccionado"
	loot_selected.custom_minimum_size.y = 40
	loot_selected.pressed.connect(func(): action_requested.emit("loot_"+str(loot_item.get_selected_metadata())))
	bag.add_child(loot_selected)
	loot_selected.set_meta("category",1)
	camp_actions = VBoxContainer.new()
	bag.add_child(camp_actions)
	camp_actions.set_meta("category",3)
	var heading = Label.new()
	heading.text = "Refugio y producción"
	camp_actions.add_child(heading)
	storage_item = OptionButton.new()
	for item in ["food","water","wood","scrap","cloth","bandage","raw_meat","cooked_meat","dirty_water","antiseptic","herbs","charcoal","seeds","fuel"]: storage_item.add_item(item)
	camp_actions.add_child(storage_item)
	for mode in ["store_","take_"]:
		var btn = Button.new()
		btn.text = "Guardar 1" if mode=="store_" else "Retirar 1"
		btn.custom_minimum_size.y = 40
		btn.pressed.connect(func(): action_requested.emit(mode+storage_item.get_item_text(storage_item.selected)))
		camp_actions.add_child(btn)
	for item in [["Almacén: 3 madera, 1 chatarra","build_storage"],["Banco: 3 madera, 3 chatarra","build_workbench"],["Huerto: 2 madera, 1 chatarra","build_garden"],["Gallinero: 3 madera, 2 tela","build_coop"],["Recolector: 3 chatarra, 1 tela","build_collector"],["Generador: 6 chatarra, 2 madera","build_generator"],["Puesto médico: 2 madera, 3 tela, 2 chatarra","build_clinic"],["Sembrar","plant"],["Regar","water_crop"],["Cosechar","harvest"],["Domesticar gallina","tame_chicken"],["Alimentar gallinas","feed_chickens"],["Recoger huevos","collect_eggs"],["Abastecer generador","fuel_generator"],["Tratamiento médico","clinic_treatment"],["Reparar arma","repair_weapon"]]:
		var btn = Button.new()
		btn.text = item[0]
		btn.custom_minimum_size.y = 40
		var action: String = item[1]
		btn.pressed.connect(func(): action_requested.emit(action))
		camp_actions.add_child(btn)
	quality_label = Label.new()
	bag.add_child(quality_label)
	quality_label.set_meta("category",5)
	quality_selector = OptionButton.new()
	for name_value in ["Automático","Bajo","Equilibrado","Alto"]: quality_selector.add_item(name_value)
	quality_selector.custom_minimum_size.y = 40
	quality_selector.item_selected.connect(func(index: int) -> void: quality_requested.emit(index-1))
	bag.add_child(quality_selector)
	quality_selector.set_meta("category",5)
	diagnostic_button = Button.new()
	diagnostic_button.text = "Diagnóstico FPS (30 s)"
	diagnostic_button.custom_minimum_size.y = 44
	diagnostic_button.pressed.connect(func(): diagnostic_requested.emit())
	bag.add_child(diagnostic_button)
	diagnostic_button.set_meta("category",5)
	diagnostic_status = Label.new()
	diagnostic_status.hide()
	bag.add_child(diagnostic_status)
	diagnostic_status.set_meta("category",5)
	diagnostic_copy = Button.new()
	diagnostic_copy.text = "Copiar informe FPS"
	diagnostic_copy.custom_minimum_size.y = 44
	diagnostic_copy.hide()
	diagnostic_copy.pressed.connect(copy_diagnostic)
	bag.add_child(diagnostic_copy)
	diagnostic_copy.set_meta("category",5)
	diagnostic_report = TextEdit.new()
	diagnostic_report.editable = false
	diagnostic_report.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	diagnostic_report.custom_minimum_size = Vector2(280,120)
	diagnostic_report.hide()
	bag.add_child(diagnostic_report)
	diagnostic_report.set_meta("category",5)
	for item in [["Descansar (táctil)","rest"],["Recoger / E","loot"],["Comer / 1","food"],["Beber / 2","water"],["Curar / 3","bandage"],["Desinfectar herida","antiseptic"],["Fabricar férula","craft_splint"],["Usar férula","splint"],["Profesión: médico","profession_medic"],["Profesión: constructor","profession_builder"],["Profesión: cazador","profession_hunter"],["Fabricar desinfectante (2 hierbas, 1 agua)","craft_antiseptic"],["Comer carne cocida","cooked_meat"],["Comer carne cruda (riesgo)","raw_meat"],["Beber agua sucia (riesgo)","dirty_water"],["Cocinar carne en refugio","cook_meat"],["Preparar carbón en refugio","make_charcoal"],["Purificar agua en refugio","purify_water"],["Recoger agua de lluvia en refugio","collect_rain"],["Fabricar venda / 4","craft_bandage"],["Reforzar bate / 5","craft_bat"],["Fabricar hacha (2 madera, 3 chatarra, 1 tela)","craft_axe"],["Fabricar lanza (3 madera, 1 chatarra, 1 tela)","craft_spear"],["Equipar bate","equip_bat"],["Equipar hacha","equip_axe"],["Equipar lanza","equip_spear"],["Crear o mejorar refugio / R","upgrade"],["Restaurar vehículo en banco de trabajo","restore_vehicle"],["Subir / bajar vehículo","drive_vehicle"],["Claxon / H","horn"],["Abastecer vehículo","refuel_vehicle"],["Reparar vehículo","repair_vehicle"],["Entrar al edificio / G","enter_building"],["Salir del edificio / G","leave_building"],["Abrir o cerrar / J","door_toggle"],["Atrancar o quitar tranca / K","door_bar"],["Forzar puerta / L","door_force"],["Guardar / F2","save"],["Cargar / F3","load"],["Volver al menú (sin guardar)","menu"]]:
		var button = Button.new()
		button.text = item[0]
		button.custom_minimum_size.y = 40
		var action: String = item[1]
		if ICONS.has(action):
			button.icon = ICONS[action]
			button.add_theme_constant_override("icon_max_width",28)
		button.pressed.connect(func() -> void: action_requested.emit(action))
		bag.add_child(button)
		button.set_meta("category",category_for(action))
	select_bag_category(0)
	for item in bag.find_children("*","Button",true,false):
		var control = item as Button
		control.clip_text = true
		if control.tooltip_text.is_empty(): control.tooltip_text = control.text
	if not mobile_mode: build_desktop_hud()
	get_viewport().size_changed.connect(layout_column)
	layout_column()

func category_for(action: String) -> int:
	if action.begins_with("craft_") or action=="make_charcoal": return 2
	if action in ["upgrade","cook_meat","purify_water","collect_rain","restore_vehicle"]: return 3
	if action in ["save","load","menu"]: return 5
	if action in ["rest","food","water","bandage","antiseptic","splint","raw_meat","cooked_meat","dirty_water","profession_medic","profession_builder","profession_hunter"]: return 0
	if action=="loot" or action.begins_with("equip_"): return 1
	return 4

func select_bag_category(index: int) -> void:
	bag_category = clampi(index,0,BAG_CATEGORIES.size()-1)
	for child in bag.get_children():
		if not child.has_meta("category"): continue
		var show_item: bool = int(child.get_meta("category"))==bag_category
		if child==camp_actions: show_item = show_item and camp_available
		if child in [diagnostic_status,diagnostic_copy,diagnostic_report]: show_item = show_item and not diagnostic_report.text.is_empty()
		child.visible = show_item
	bag_scroll.scroll_vertical = 0

func update_vital_visibility() -> void:
	if mobile_mode: return
	for key in ["food","water","rest"]:
		vitals[key].get_parent().visible = bag.visible or vitals[key].value<=35.0
	vitals.noise.get_parent().visible = bag.visible or vitals.noise.value>=0.5

func add_vital(key: String,caption: String,tint: Color) -> void:
	var line = HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header_text.add_child(line)
	var name_label = Label.new()
	name_label.text = caption
	name_label.custom_minimum_size.x = 86
	name_label.add_theme_font_size_override("font_size",12)
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(name_label)
	var bar = ProgressBar.new()
	bar.max_value = 100.0
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(70,8)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fill = StyleBoxFlat.new()
	fill.bg_color = tint
	fill.set_corner_radius_all(2)
	var back = StyleBoxFlat.new()
	back.bg_color = Color("#30372f")
	back.set_corner_radius_all(2)
	bar.add_theme_stylebox_override("fill",fill)
	bar.add_theme_stylebox_override("background",back)
	line.add_child(bar)
	var value = Label.new()
	value.custom_minimum_size.x = 30
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value.add_theme_font_size_override("font_size",12)
	value.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(value)
	vitals[key] = bar
	vital_labels[key] = value

func refresh_noise(signal_value: Dictionary) -> void:
	var radius: float = signal_value.get("radius",0.0)
	vitals.noise.value = radius
	vital_labels.noise.text = "En calma" if radius<0.5 else "%d m · %s" % [roundi(radius),NOISE_LABELS.get(signal_value.get("kind",""),"actividad")]
	if is_instance_valid(bag): update_vital_visibility()

func build_desktop_hud() -> void:
	map_panel = VBoxContainer.new()
	map_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_panel.add_theme_constant_override("separation",3)
	add_child(map_panel)
	minimap = LocalMap.new()
	map_panel.add_child(minimap)
	var caption = Label.new()
	caption.text = "ENTORNO LOCAL · 84 m"
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.add_theme_font_size_override("font_size",11)
	caption.add_theme_color_override("font_color",Color("#dfdfc9"))
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_panel.add_child(caption)
	var quick_panel = PanelContainer.new()
	quick_panel.name = "QuickAccess"
	quick_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	quick_panel.add_theme_stylebox_override("panel",panel_style(Color(0.075,0.10,0.09,0.91)))
	add_child(quick_panel)
	var column = VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	quick_panel.add_child(column)
	weapon_label = Label.new()
	weapon_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	weapon_label.add_theme_font_size_override("font_size",13)
	weapon_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(weapon_label)
	quick_bar = HBoxContainer.new()
	quick_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	quick_bar.add_theme_constant_override("separation",5)
	column.add_child(quick_bar)
	for entry in [["food","1","Comer"],["water","2","Beber"],["bandage","3","Venda"],["craft_bandage","4","Fabricar venda"],["craft_bat","5","Reforzar bate"]]:
		var action: String = entry[0]
		var button = Button.new()
		button.custom_minimum_size = Vector2(72,34)
		button.focus_mode = Control.FOCUS_NONE
		button.tooltip_text = entry[2]
		button.add_theme_font_size_override("font_size",12)
		button.add_theme_stylebox_override("normal",panel_style(Color("#29382e")))
		button.add_theme_stylebox_override("hover",panel_style(Color("#41513b")))
		button.add_theme_stylebox_override("disabled",panel_style(Color("#262c27")))
		button.pressed.connect(func(): action_requested.emit(action))
		quick_bar.add_child(button)
		quick_buttons[action] = button
		if action.begins_with("craft_"): button.hide()
	bag.visibility_changed.connect(layout_column)
	quick_panel.minimum_size_changed.connect(func(): layout_column.call_deferred())

func refresh_map(at: Vector2,facing: Vector2,presenter,camps: Dictionary,explored: Dictionary = {}) -> void:
	if is_instance_valid(minimap):
		if minimap.indoors:
			minimap.indoors = false
			layout_column()
		if map_panel.visible: minimap.refresh(at,facing,presenter,camps,explored)

func map_interior() -> void:
	if is_instance_valid(minimap):
		minimap.set_indoor()
		map_panel.hide()

static func panel_style(tint: Color) -> StyleBoxFlat:
	var style = StyleBoxFlat.new()
	style.bg_color = tint
	style.border_color = Color(0.45,0.49,0.36,0.70)
	style.set_border_width_all(1)
	style.set_corner_radius_all(7)
	style.content_margin_left = 10.0
	style.content_margin_right = 10.0
	style.content_margin_top = 7.0
	style.content_margin_bottom = 7.0
	return style

func attach_status(status: Label) -> void:
	hud_status = status
	status.reparent(header_text,false)
	header_text.move_child(status,0)
	status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.add_theme_color_override("font_color",Color("#f3e8d1"))
	status.add_theme_font_size_override("font_size",13)

func layout_column() -> void:
	var available: Vector2 = get_viewport_rect().size
	var width: float = 298.0 if mobile_mode else (340.0 if bag.visible else 228.0)
	hud_column.size = Vector2(minf(width,maxf(160.0,available.x-24.0)),maxf(180.0,available.y-24.0))
	update_vital_visibility()
	if is_instance_valid(map_panel):
		map_panel.visible = available.x>=740.0 and available.y>=360.0 and not bag.visible and not minimap.indoors
		map_panel.position = Vector2(available.x-180.0,12.0)
		var panel: Control = get_node("QuickAccess")
		panel.visible = available.x>=600.0 and available.y>=320.0 and not bag.visible
		panel.size = panel.get_combined_minimum_size()
		panel.position = Vector2((available.x-panel.size.x)*0.5,available.y-panel.size.y-12.0)

func toggle_bag() -> void:
	bag.visible = not bag.visible
	if bag.visible:
		bag_sections.select(0)
		select_bag_category(0)

func refresh(model: RefCounted,site: String,stock: Dictionary,rest_bonus: float,inside: bool = false) -> void:
	var n = model.needs
	var inv = model.inventory
	summary.text = "Hambre %d · Sed %d · Fatiga %d · Energía %d" % [int(n.hunger),int(n.thirst),int(n.fatigue),int(n.stamina)]
	var values = {"hp":n.hp,"stamina":n.stamina,"food":100.0-n.hunger,"water":100.0-n.thirst,"rest":100.0-n.fatigue}
	for key in values:
		vitals[key].value = clampf(float(values[key]),0.0,100.0)
		vital_labels[key].text = str(int(values[key]))
	update_vital_visibility()
	if is_instance_valid(quick_bar):
		weapon_label.text = "%s · Estado %d%%" % [model.weapon_profile().label,int(model.durability[model.equipped])]
		var food: int = inv.count("food")
		var water: int = inv.count("water")
		var bandage: int = inv.count("bandage")
		quick_buttons.food.text = "1 · Comer\n%d" % food
		quick_buttons.water.text = "2 · Beber\n%d" % water
		quick_buttons.bandage.text = "3 · Venda\n%d" % bandage
		quick_buttons.craft_bandage.text = "4 · Fabricar\nVenda"
		quick_buttons.craft_bat.text = "5 · Reforzar\nBate"
		quick_buttons.food.disabled = food==0
		quick_buttons.water.disabled = water==0
		quick_buttons.bandage.disabled = bandage==0
		quick_buttons.craft_bandage.disabled = inv.count("cloth")<2
		quick_buttons.craft_bat.disabled = inv.count("wood")<2 or inv.count("scrap")<2 or inv.count("cloth")<1 or inv.count("reinforced_bat")>0
	var detail: String = "" if not mobile_mode else "Busca recursos en edificios, árboles y plantas."
	if site!="":
		detail = "E: registrar el contenedor" if inside else "Busca la puerta · E / G: entrar"
	if rest_bonus>0.0: detail += " | Mantén T para descansar"
	if model.feedback_time>0.0: detail = model.feedback
	var warnings: PackedStringArray = []
	if n.bleeding>0.5: warnings.append("Hemorragia %.0f · %s" % [n.bleeding,"3: venda" if inv.count("bandage")>0 else ("4: fabricar venda" if inv.count("cloth")>=2 else "busca vendas")])
	if n.infection>0.5: warnings.append("Infección %.0f · %s" % [n.infection,"desinfectante en mochila" if inv.count("antiseptic")>0 else "busca desinfectante"])
	if n.sickness>10.0: warnings.append("Malestar")
	if n.trauma>10.0: warnings.append("Lesión")
	if n.temperature<35.0: warnings.append("Frío")
	if inv.weight()/maxf(0.1,inv.capacity)>0.85: warnings.append("Carga alta")
	if not warnings.is_empty(): detail = " · ".join(warnings)+"\n"+detail
	context_label.text = detail
	context_label.visible = not detail.is_empty()
	camp_available = model.refuge.camps.has(site)
	if bag.visible:
		camp_actions.visible = camp_available and bag_category==3
		for i in range(loot_item.item_count):
			var key: String = loot_item.get_item_metadata(i)
			var label: String = loot_item.get_item_text(i).split(" (")[0]
			loot_item.set_item_text(i,label+" (%d)" % int(stock.get(key,0)) if inside else label)
		bag_label.text = "Peso %.1f / %.1f kg\nComida %d | Agua %d | Vendas %d\nMadera %d | Chatarra %d | Tela %d\nArma: %s | Hachas %d | Lanzas %d" % [inv.weight(),inv.capacity,inv.count("food"),inv.count("water"),inv.count("bandage"),inv.count("wood"),inv.count("scrap"),inv.count("cloth"),model.weapon_profile().label,inv.count("axe"),inv.count("spear")]
		bag_label.text += "\nHeridas %.0f | Infección %.0f | Malestar %.0f\nHumedad %.0f | Temperatura %.1f °C\nCarne cruda %d | Cocida %d | Agua sucia %d\nHierbas %d | Carbón %d | Desinfectante %d" % [n.bleeding,n.infection,n.sickness,n.wetness,n.temperature,inv.count("raw_meat"),inv.count("cooked_meat"),inv.count("dirty_water"),inv.count("herbs"),inv.count("charcoal"),inv.count("antiseptic")]
		bag_label.text += "\nSemillas %d | Combustible %d | Arma %.0f%%\nCombate Nv.%d | Fabricación Nv.%d | Recolección Nv.%d" % [inv.count("seeds"),inv.count("fuel"),model.durability[model.equipped],model.level("combat"),model.level("crafting"),model.level("gathering")]
		bag_label.text += "\nDolor %.0f | Lesión %.0f | Férulas %d\nProfesión: %s" % [n.pain,n.trauma,inv.count("splint"),model.profession]
		if model.transport.owned: bag_label.text += "\nVehículo: combustible %.0f%% | condición %.0f%%" % [model.transport.fuel,model.transport.condition]
		if model.campsystems.records.has(site):
			var camp: Dictionary = model.campsystems.records[site]
			bag_label.text += "\nAlmacén %.1f/60 kg | Gallinas %d | Energía %s" % [inv.weight_of(camp.stock),camp.chickens,"activa" if model.campsystems.powered(site,model.survival_time) else "apagada"]
			if camp.crop_at>=0: bag_label.text += "\nHuerto: "+("regar" if camp.crop_ready<0 else ("listo" if model.survival_time>=camp.crop_ready else "%d s" % int(camp.crop_ready-model.survival_time)))

func set_quality_status(level: int,automatic: bool) -> void:
	quality_label.text = "Gráficos: "+["Bajo","Equilibrado","Alto"][clampi(level,0,2)]
	quality_selector.select(0 if automatic else clampi(level,0,2)+1)

func diagnostic_started() -> void:
	diagnostic_button.disabled = true
	diagnostic_report.clear()
	diagnostic_copy.hide()
	diagnostic_report.hide()
	diagnostic_status.hide()
	bag.hide()
	diagnostic_banner.text = "Midiendo FPS: 30 s"
	diagnostic_banner.show()

func diagnostic_progress(seconds: int) -> void:
	diagnostic_banner.text = "Midiendo FPS: %d s" % seconds

func diagnostic_finished(report: String) -> void:
	diagnostic_button.disabled = false
	diagnostic_banner.text = "Informe listo: abre la mochila"
	diagnostic_status.text = "Informe listo para copiar."
	diagnostic_report.text = report
	select_bag_category(bag_category)

func copy_diagnostic() -> void:
	if diagnostic_report.text.is_empty(): return
	DisplayServer.clipboard_set(diagnostic_report.text)
	diagnostic_status.text = "Pega el informe en el chat."
