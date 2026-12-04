extends CanvasLayer
## Modal death screen; independent of the gameplay touch controller.
signal action_requested(action: String)
var backdrop: ColorRect
var load_button: Button
var new_button: Button
var menu_button: Button
var feedback: Label
var stats: Label
var confirming: bool = false

func _ready() -> void:
	layer = 100
	backdrop = ColorRect.new()
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.025,0.035,0.032,0.90)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	var center = CenterContainer.new()
	backdrop.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel = VBoxContainer.new()
	panel.custom_minimum_size.x = 310
	panel.add_theme_constant_override("separation",14)
	center.add_child(panel)
	var heading = Label.new()
	heading.text = "HAS MUERTO"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size",38)
	heading.add_theme_color_override("font_color",Color("#d99083"))
	panel.add_child(heading)
	stats = Label.new()
	stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(stats)
	load_button = make_button(panel,"Cargar última partida","load")
	new_button = make_button(panel,"Nueva partida","new")
	menu_button = make_button(panel,"Menú principal","menu")
	feedback = Label.new()
	feedback.custom_minimum_size.x = 300
	feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	feedback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(feedback)
	hide()

func make_button(parent: Control,caption: String,action: String) -> Button:
	var button = Button.new()
	button.text = caption
	button.custom_minimum_size.y = 58
	button.add_theme_font_size_override("font_size",20)
	parent.add_child(button)
	button.pressed.connect(func(): choose(action))
	return button

func present(day: int,hour: int,has_save: bool) -> void:
	stats.text = "Sobreviviste hasta el día %d · %02d:00" % [day,hour]
	load_button.disabled = not has_save
	new_button.disabled = false
	menu_button.disabled = false
	confirming = false
	new_button.text = "Nueva partida"
	feedback.text = "" if has_save else "No hay una partida guardada disponible."
	show()

func choose(action: String) -> void:
	if not visible: return
	if action=="load" and load_button.disabled: return
	if action=="new" and not confirming:
		confirming = true
		new_button.text = "Confirmar nueva partida"
		feedback.text = "Empezarás desde cero. El guardado anterior no se borrará."
		return
	set_busy(true)
	action_requested.emit(action)

func set_busy(value: bool) -> void:
	load_button.disabled = value or not bool(load_button.get_meta("available",true))
	new_button.disabled = value
	menu_button.disabled = value

func failed(message: String,has_save: bool) -> void:
	load_button.set_meta("available",has_save)
	set_busy(false)
	confirming = false
	new_button.text = "Nueva partida"
	feedback.text = message
