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
var move_origin: Vector2
var aim_origin: Vector2
var move_zone: Rect2
var aim_zone: Rect2
var fire_zone: Rect2
var fire_id: int = NONE
var fire_held: bool = false
var remembered_aim: Vector2 = Vector2.ZERO
var run_zone: Rect2
var loot_zone: Rect2
signal action_requested(action: String)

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
	move_origin = move_center
	aim_origin = aim_center
	move_zone = Rect2(safe.position.x,safe.end.y-radius*2.8,radius*3.1,radius*2.8)
	aim_zone = Rect2(safe.end.x-radius*2.7,safe.end.y-radius*2.8,radius*2.7,radius*2.8)
	fire_zone = Rect2(aim_center+Vector2(-radius*2.15,-radius*0.7),Vector2(radius*0.95,radius*0.95))
	run_zone = Rect2(move_center+Vector2(-radius*0.6,-radius*2.0),Vector2(radius*1.2,radius*0.7))
	loot_zone = Rect2(aim_center+Vector2(-radius*0.6,-radius*2.0),Vector2(radius*1.2,radius*0.7))
	queue_redraw()

func axis_at(point: Vector2,center: Vector2) -> Vector2:
	var raw: Vector2 = (point-center)/radius
	var strength: float = raw.length()
	if strength<=0.09: return Vector2.ZERO
	return raw.normalized()*pow(clampf((strength-0.09)/0.91,0.0,1.0),1.15)

func begin(index: int,point: Vector2) -> bool:
	if not enabled: return false
	if index==move_id or index==aim_id or index==fire_id: return true
	if run_zone.has_point(point):
		action_requested.emit("run")
		return true
	if loot_zone.has_point(point):
		action_requested.emit("loot")
		return true
	if fire_zone.has_point(point) and fire_id==NONE:
		fire_id = index
		fire_held = true
	elif move_id==NONE and move_zone.has_point(point):
		move_id = index
		move_origin = point
		move_axis = Vector2.ZERO
	elif aim_id==NONE and aim_zone.has_point(point):
		aim_id = index
		aim_origin = point
		aim_axis = Vector2.ZERO
	else: return false
	queue_redraw()
	return true

func drag(index: int,point: Vector2) -> bool:
	if index==move_id: move_axis = axis_at(point,move_origin)
	elif index==aim_id:
		aim_axis = axis_at(point,aim_origin)
		if aim_axis.length()>0.12: remembered_aim = aim_axis.normalized()
	elif index==fire_id: return true
	else: return false
	queue_redraw()
	return true

func end(index: int) -> bool:
	if index==move_id:
		move_id = NONE
		move_axis = Vector2.ZERO
		move_origin = move_center
	elif index==aim_id:
		aim_id = NONE
		aim_axis = Vector2.ZERO
		aim_origin = aim_center
	elif index==fire_id:
		fire_id = NONE
		fire_held = false
	else: return false
	queue_redraw()
	return true

func clear_input() -> void:
	move_id = NONE
	aim_id = NONE
	fire_id = NONE
	fire_held = false
	move_axis = Vector2.ZERO
	aim_axis = Vector2.ZERO
	remembered_aim = Vector2.ZERO
	move_origin = move_center
	aim_origin = aim_center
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

func _notification(what: int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT or what==NOTIFICATION_APPLICATION_PAUSED: clear_input()

func _draw() -> void:
	if not enabled: return
	for i in range(2):
		var center: Vector2 = move_origin if i==0 else aim_origin
		var axis: Vector2 = move_axis if i==0 else aim_axis
		draw_circle(center,radius,Color(0.04,0.06,0.05,0.35))
		draw_arc(center,radius,0,TAU,48,Color(0.8,0.85,0.76,0.65),2.0)
		draw_circle(center+axis*radius*0.75,radius*0.28,Color(0.8,0.85,0.76,0.65))
		draw_string(ThemeDB.fallback_font,center+Vector2(-radius,radius+20), "Mover" if i==0 else "Apuntar",HORIZONTAL_ALIGNMENT_CENTER,radius*2,16)

	for item in [[run_zone,"Correr"],[loot_zone,"Recoger"],[fire_zone,"Atacar"]]:
		var rect: Rect2 = item[0]
		draw_rect(rect,Color(0.06,0.10,0.08,0.65))
		draw_string(ThemeDB.fallback_font,Vector2(rect.position.x,rect.get_center().y+6.0),item[1],HORIZONTAL_ALIGNMENT_CENTER,rect.size.x,18)
