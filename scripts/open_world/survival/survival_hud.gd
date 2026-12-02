extends Control
signal action_requested(action: String)
signal quality_requested(value: int)
signal diagnostic_requested
var diagnostic_button: Button
var diagnostic_status: Label
var diagnostic_copy: Button
var diagnostic_report: TextEdit
var diagnostic_banner: Label
var quality_selector: OptionButton
var quality_label: Label
var summary: Label
var context_label: Label
var bag: VBoxContainer
var bag_label: Label
var mobile_mode: bool = false
var toggle: Button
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
	root.position = Vector2(16,44)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	summary = Label.new()
	root.add_child(summary)
	context_label = Label.new()
	root.add_child(context_label)
	toggle = Button.new()
	toggle.text = "" if mobile_mode else "Mochila / I"
	toggle.icon = preload("res://assets/ui/open_world/bag.svg")
	toggle.expand_icon = true
	toggle.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toggle.custom_minimum_size = Vector2(62,56) if mobile_mode else Vector2(148,40)
	toggle.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	toggle.tooltip_text = "Mochila"
	toggle.add_theme_constant_override("icon_max_width",36)
	toggle.pressed.connect(toggle_bag)
	root.add_child(toggle)
	diagnostic_banner = Label.new()
	diagnostic_banner.hide()
	root.add_child(diagnostic_banner)
	bag = VBoxContainer.new()
	var scroll = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(280,340)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	scroll.add_child(bag)
	bag.visibility_changed.connect(func(): scroll.visible = bag.visible)
	bag.visible = false
	scroll.visible = false
	bag_label = Label.new()
	bag.add_child(bag_label)
	quality_label = Label.new()
	bag.add_child(quality_label)
	quality_selector = OptionButton.new()
	for name_value in ["Automático","Bajo","Equilibrado","Alto"]: quality_selector.add_item(name_value)
	quality_selector.custom_minimum_size.y = 40
	quality_selector.item_selected.connect(func(index: int) -> void: quality_requested.emit(index-1))
	bag.add_child(quality_selector)
	diagnostic_button = Button.new()
	diagnostic_button.text = "Diagnóstico FPS (30 s)"
	diagnostic_button.custom_minimum_size.y = 44
	diagnostic_button.pressed.connect(func(): diagnostic_requested.emit())
	bag.add_child(diagnostic_button)
	diagnostic_status = Label.new()
	diagnostic_status.hide()
	bag.add_child(diagnostic_status)
	diagnostic_copy = Button.new()
	diagnostic_copy.text = "Copiar informe FPS"
	diagnostic_copy.custom_minimum_size.y = 44
	diagnostic_copy.hide()
	diagnostic_copy.pressed.connect(copy_diagnostic)
	bag.add_child(diagnostic_copy)
	diagnostic_report = TextEdit.new()
	diagnostic_report.editable = false
	diagnostic_report.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	diagnostic_report.custom_minimum_size = Vector2(280,120)
	diagnostic_report.hide()
	bag.add_child(diagnostic_report)
	for item in [["Descansar (táctil)","rest"],["Recoger / E","loot"],["Comer / 1","food"],["Beber / 2","water"],["Curar / 3","bandage"],["Desinfectar herida","antiseptic"],["Fabricar desinfectante (2 hierbas, 1 agua)","craft_antiseptic"],["Comer carne cocida","cooked_meat"],["Comer carne cruda (riesgo)","raw_meat"],["Beber agua sucia (riesgo)","dirty_water"],["Cocinar carne en refugio","cook_meat"],["Preparar carbón en refugio","make_charcoal"],["Purificar agua en refugio","purify_water"],["Recoger agua de lluvia en refugio","collect_rain"],["Fabricar venda / 4","craft_bandage"],["Reforzar bate / 5","craft_bat"],["Fabricar hacha (2 madera, 3 chatarra, 1 tela)","craft_axe"],["Fabricar lanza (3 madera, 1 chatarra, 1 tela)","craft_spear"],["Equipar bate","equip_bat"],["Equipar hacha","equip_axe"],["Equipar lanza","equip_spear"],["Crear o mejorar refugio / R","upgrade"],["Guardar / F2","save"],["Cargar / F3","load"],["Salir sin guardar / Esc","menu"]]:
		var button = Button.new()
		button.text = item[0]
		button.custom_minimum_size.y = 40
		var action: String = item[1]
		if ICONS.has(action):
			button.icon = ICONS[action]
			button.add_theme_constant_override("icon_max_width",28)
		button.pressed.connect(func() -> void: action_requested.emit(action))
		bag.add_child(button)

func toggle_bag() -> void:
	bag.visible = not bag.visible

func refresh(model: RefCounted,site: String,stock: Dictionary,rest_bonus: float) -> void:
	var n = model.needs
	var inv = model.inventory
	summary.text = "Hambre %d | Sed %d | Fatiga %d | Energía %d" % [int(n.hunger),int(n.thirst),int(n.fatigue),int(n.stamina)]
	var detail: String = "Busca recursos en edificios, árboles y plantas."
	if site!="":
		detail = "E: recoger | R: refugio | Comida %d Agua %d Madera %d Chatarra %d Tela %d" % [int(stock.get("food",0)),int(stock.get("water",0)),int(stock.get("wood",0)),int(stock.get("scrap",0)),int(stock.get("cloth",0))]
	if rest_bonus>0.0: detail += " | Mantén T para descansar"
	if model.feedback_time>0.0: detail = model.feedback
	var warnings: PackedStringArray = []
	if n.bleeding>0.5: warnings.append("Hemorragia")
	if n.infection>0.5: warnings.append("Infección")
	if n.sickness>10.0: warnings.append("Malestar")
	if n.temperature<35.0: warnings.append("Frío")
	if inv.weight()/maxf(0.1,inv.capacity)>0.85: warnings.append("Carga alta")
	if not warnings.is_empty(): detail = " · ".join(warnings)+"\n"+detail
	context_label.text = detail
	if bag.visible:
		bag_label.text = "Peso %.1f / %.1f kg\nComida %d | Agua %d | Vendas %d\nMadera %d | Chatarra %d | Tela %d\nArma: %s | Hachas %d | Lanzas %d" % [inv.weight(),inv.capacity,inv.count("food"),inv.count("water"),inv.count("bandage"),inv.count("wood"),inv.count("scrap"),inv.count("cloth"),model.weapon_profile().label,inv.count("axe"),inv.count("spear")]
		bag_label.text += "\nHeridas %.0f | Infección %.0f | Malestar %.0f\nHumedad %.0f | Temperatura %.1f °C\nCarne cruda %d | Cocida %d | Agua sucia %d\nHierbas %d | Carbón %d | Desinfectante %d" % [n.bleeding,n.infection,n.sickness,n.wetness,n.temperature,inv.count("raw_meat"),inv.count("cooked_meat"),inv.count("dirty_water"),inv.count("herbs"),inv.count("charcoal"),inv.count("antiseptic")]

func set_quality_status(level: int,automatic: bool) -> void:
	quality_label.text = "Gráficos: "+["Bajo","Equilibrado","Alto"][clampi(level,0,2)]
	quality_selector.select(0 if automatic else clampi(level,0,2)+1)

func diagnostic_started() -> void:
	diagnostic_button.disabled = true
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
	diagnostic_status.show()
	diagnostic_report.text = report
	diagnostic_report.show()
	diagnostic_copy.show()

func copy_diagnostic() -> void:
	if diagnostic_report.text.is_empty(): return
	DisplayServer.clipboard_set(diagnostic_report.text)
	diagnostic_status.text = "Pega el informe en el chat."
