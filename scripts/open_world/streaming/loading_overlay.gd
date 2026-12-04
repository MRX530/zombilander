extends CanvasLayer
var label: Label
var progress: ProgressBar
func _ready() -> void:
	layer = 90
	var bg = ColorRect.new()
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color("#151e1b")
	var center = CenterContainer.new()
	bg.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column = VBoxContainer.new()
	column.custom_minimum_size.x = 300
	column.add_theme_constant_override("separation",16)
	center.add_child(column)
	var title = Label.new()
	title.text = "ZOMBILANDER"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size",34)
	column.add_child(title)
	label = Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(label)
	progress = ProgressBar.new()
	progress.custom_minimum_size = Vector2(300,22)
	progress.max_value = 100.0
	column.add_child(progress)
	update_progress("Preparando mundo",0.0)
func update_progress(message: String,value: float) -> void:
	label.text = message
	progress.value = clampf(value,0.0,100.0)
