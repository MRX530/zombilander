extends Control
## Independent dual-stick input. No references to the horde controller.
const NONE: int = -1
var move_id: int = NONE
var aim_id: int = NONE
var move_axis: Vector2 = Vector2.ZERO
var aim_axis: Vector2 = Vector2.ZERO
var move_center: Vector2
var aim_center: Vector2
var radius: float = 72.0
var enabled: bool = false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(layout)
	layout()

func layout() -> void:
	clear_input()
	var safe: Rect2 = get_viewport_rect().grow(-20.0)
	if OS.has_feature("ios"):
		var physical: Rect2i = DisplayServer.get_display_safe_area()
		var inverse: Transform2D = get_viewport().get_screen_transform().affine_inverse()
		var candidate = Rect2(inverse*Vector2(physical.position),Vector2(physical.size)*inverse.get_scale().abs()).intersection(safe)
		if candidate.size.x>safe.size.x*0.6 and candidate.size.y>safe.size.y*0.6: safe = candidate
	radius = clampf(safe.size.y*0.115,48.0,86.0)
	move_center = safe.position+Vector2(radius+24.0,safe.size.y-radius-28.0)
	aim_center = safe.end-Vector2(radius+24.0,radius+28.0)
	queue_redraw()

func axis_at(point: Vector2,center: Vector2) -> Vector2:
	var raw: Vector2 = (point-center)/radius
	var strength: float = raw.length()
	if strength<=0.12: return Vector2.ZERO
	return raw.normalized()*clampf((strength-0.12)/0.88,0.0,1.0)

func begin(index: int,point: Vector2) -> bool:
	if not enabled: return false
	if move_id==NONE and point.distance_to(move_center)<=radius*1.35:
		move_id = index
		move_axis = axis_at(point,move_center)
	elif aim_id==NONE and point.distance_to(aim_center)<=radius*1.35:
		aim_id = index
		aim_axis = axis_at(point,aim_center)
	else: return false
	queue_redraw()
	return true

func drag(index: int,point: Vector2) -> bool:
	if index==move_id: move_axis = axis_at(point,move_center)
	elif index==aim_id: aim_axis = axis_at(point,aim_center)
	else: return false
	queue_redraw()
	return true

func end(index: int) -> bool:
	if index==move_id:
		move_id = NONE
		move_axis = Vector2.ZERO
	elif index==aim_id:
		aim_id = NONE
		aim_axis = Vector2.ZERO
	else: return false
	queue_redraw()
	return true

func clear_input() -> void:
	move_id = NONE
	aim_id = NONE
	move_axis = Vector2.ZERO
	aim_axis = Vector2.ZERO
	queue_redraw()

func set_active(value: bool) -> void:
	if enabled==value: return
	enabled = value
	visible = value
	clear_input()

func _input(event: InputEvent) -> void:
	if not enabled: return
	var handled: bool = false
	if event is InputEventScreenTouch:
		handled = begin(event.index,event.position) if event.pressed and not event.canceled else end(event.index)
	elif event is InputEventScreenDrag: handled = drag(event.index,event.position)
	if handled: get_viewport().set_input_as_handled()

static func world_axis(axis: Vector2) -> Vector3:
	return (Vector3(-1,0,1).normalized()*axis.x+Vector3(1,0,1).normalized()*axis.y).limit_length(1.0)

func _draw() -> void:
	if not enabled: return
	for i in range(2):
		var center: Vector2 = move_center if i==0 else aim_center
		var axis: Vector2 = move_axis if i==0 else aim_axis
		draw_circle(center,radius,Color(0.04,0.06,0.05,0.35))
		draw_arc(center,radius,0,TAU,48,Color(0.8,0.85,0.76,0.65),2.0)
		draw_circle(center+axis*radius*0.75,radius*0.28,Color(0.8,0.85,0.76,0.65))
		draw_string(ThemeDB.fallback_font,center+Vector2(-radius,radius+20), "Mover" if i==0 else "Apuntar / atacar",HORIZONTAL_ALIGNMENT_CENTER,radius*2,16)
