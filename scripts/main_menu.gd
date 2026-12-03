extends Control
const ARENA: String = "res://scenes/arena.tscn"
const OPEN_WORLD: String = "res://scenes/open_world_exploration.tscn"
const Exploration = preload("res://scripts/open_world/exploration.gd")
const Store = preload("res://scripts/open_world/persistence/save_store.gd")
const Session = preload("res://scripts/open_world/persistence/session_snapshot.gd")
var feedback: Label
var switching: bool = false

func _ready() -> void:
	var bg = ColorRect.new()
	bg.color = Color("#151e1b")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var center = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var column = VBoxContainer.new()
	column.custom_minimum_size.x = 320
	column.add_theme_constant_override("separation",12)
	center.add_child(column)
	var heading = Label.new()
	heading.text = "ZOMBILANDER"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size",40)
	column.add_child(heading)
	var subtitle = Label.new()
	subtitle.text = "Alpha experimental — 1.7"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(subtitle)
	add_option(column,"Mundo abierto — nueva partida",func(): launch(OPEN_WORLD))
	add_option(column,"Continuar mundo abierto",continue_world)
	add_option(column,"Hordas por niveles",func(): launch(ARENA))
	feedback = Label.new()
	feedback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(feedback)

func add_option(parent: VBoxContainer,label: String,action: Callable) -> void:
	var button = Button.new()
	button.text = label
	button.custom_minimum_size.y = 56
	button.pressed.connect(action)
	parent.add_child(button)

func launch(path: String) -> void:
	if switching: return
	Exploration.pending_session = {}
	_switch_scene(path)

func continue_world() -> void:
	if switching: return
	var result: Dictionary = Store.new().load_valid(Session.validate_living)
	if result.is_empty():
		feedback.text = "No hay una partida válida."
		return
	var restored: Dictionary = Session.stage(result.payload,1 if OS.has_feature("mobile") else 2)
	if restored.is_empty():
		feedback.text = "No se pudo preparar la partida guardada."
		return
	restored["recovered"] = result.recovered
	Exploration.pending_session = restored
	_switch_scene(OPEN_WORLD)

func _switch_scene(path: String) -> void:
	if switching: return
	switching = true
	if get_tree().change_scene_to_file(path)!=OK:
		switching = false
		Exploration.pending_session = {}
		feedback.text = "No se pudo abrir el modo seleccionado."
