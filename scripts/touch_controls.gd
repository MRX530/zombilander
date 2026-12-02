extends Control
const NONE = -999
const PREVIEW_FINGER = -100
const DEAD_ZONE = 0.13
const Rules = preload("res://scripts/rules.gd")
const Factions = preload("res://scripts/factions.gd")
var game
var enabled: bool = false
var active: bool = false
var drawer: bool = false
var rally_mode: bool = false
var move_id: int = NONE
var aim_id: int = NONE
var fire_id: int = NONE
var move_axis: Vector2 = Vector2.ZERO
var aim_axis: Vector2 = Vector2.ZERO
var fire_held: bool = false
var sprint_latched: bool = false
var safe: Rect2
var move_center: Vector2
var aim_center: Vector2
var radius: float = 70.0
var buttons: Dictionary = {}
var menu_buttons: Dictionary = {}
var scale_factor: float = 1.0

func setup(controller) -> void:
	game = controller
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(layout)
	layout()
	hide()

func set_enabled(value: bool) -> void:
	enabled = value
	clear_input()
	layout()
	update_visibility()

func update_visibility() -> void:
	active = enabled and not game.paused and (game.phase==1 or game.phase==2)
	visible = active
	if not active:
		clear_input()
	queue_redraw()

func clear_input() -> void:
	move_id = NONE
	aim_id = NONE
	fire_id = NONE
	move_axis = Vector2.ZERO
	aim_axis = Vector2.ZERO
	fire_held = false
	sprint_latched = false
	drawer = false
	rally_mode = false
	queue_redraw()

func layout() -> void:
	var view = get_viewport_rect()
	var margin = Vector2(18,18)
	safe = Rect2(margin,view.size-margin*2.0)
	if OS.has_feature("ios"):
		var physical = DisplayServer.get_display_safe_area()
		var transform = get_viewport().get_screen_transform().affine_inverse()
		var candidate = Rect2(transform*Vector2(physical.position),Vector2(physical.size)*transform.get_scale().abs())
		var clipped = candidate.intersection(view)
		if clipped.size.x>view.size.x*0.65 and clipped.size.y>view.size.y*0.65:
			safe = clipped.grow(-12.0)
	scale_factor = clampf(safe.size.y/680.0,0.65,1.25)
	radius = 88.0*scale_factor
	move_center = Vector2(safe.position.x+126*scale_factor,safe.end.y-140*scale_factor)
	aim_center = Vector2(safe.end.x-126*scale_factor,safe.end.y-140*scale_factor)
	buttons.clear()
	var s = scale_factor
	var top = safe.position.y
	var cx = safe.get_center().x
	buttons["pause"] = Rect2(Vector2(cx-162*s,top),Vector2(100,76)*s)
	buttons["menu"] = Rect2(Vector2(cx-50*s,top),Vector2(100,76)*s)
	buttons["map"] = Rect2(Vector2(cx+62*s,top),Vector2(100,76)*s)
	buttons["run"] = Rect2(move_center+Vector2(-60,-186)*s,Vector2(120,78)*s)
	buttons["dodge"] = Rect2(aim_center+Vector2(-60,-186)*s,Vector2(120,78)*s)
	buttons["fire"] = Rect2(aim_center+Vector2(-216,-36)*s,Vector2(116,78)*s)
	buttons["weapon"] = Rect2(aim_center+Vector2(-216,-122)*s,Vector2(116,78)*s)
	buttons["reload"] = Rect2(aim_center+Vector2(-216,50)*s,Vector2(116,78)*s)
	var width = minf(220*s,(safe.size.x-36)/3.0)
	var height = 76*s
	menu_buttons.clear()
	var actions = ["upgrade","repair","weapon_upgrade","craft","ammo","trap","recruit","policy","rally","trade1","trade2","trade3","night","zoom_in","zoom_out","inventory","rotate","cancel_build"]
	for i in range(actions.size()):
		var col = i%3
		var row = floori(i/3.0)
		menu_buttons[actions[i]] = Rect2(Vector2(cx+(col-1.5)*(width+6)+3,safe.get_center().y+(row-3.0)*(height+7)),Vector2(width,height))
	queue_redraw()

func normalized_axis(point: Vector2,center: Vector2) -> Vector2:
	var raw = (point-center)/radius
	var length_value = raw.length()
	if length_value<=DEAD_ZONE:
		return Vector2.ZERO
	return raw.normalized()*clampf((length_value-DEAD_ZONE)/(1.0-DEAD_ZONE),0.0,1.0)

func begin_touch(index: int,point: Vector2) -> bool:
	if not active:
		return false
	if index==move_id or index==aim_id or index==fire_id:
		return true
	for key in ["pause","menu","map"]:
		if buttons[key].has_point(point):
			invoke(key)
			return true
	if drawer:
		for key in menu_buttons:
			if menu_buttons[key].has_point(point):
				invoke(key)
				return true
		drawer = false
		queue_redraw()
		return true
	if game.build_kind>=0 and safe.has_point(point):
		game.place_selected_build(game.aim_at_screen(point))
		return true
	if rally_mode:
		rally_mode = false
		game.companions.set_rally(game.aim_at_screen(point))
		queue_redraw()
		return true
	for key in ["run","dodge","fire","weapon","reload"]:
		if buttons[key].has_point(point):
			if key=="fire" and fire_id==NONE:
				fire_id = index
				fire_held = true
				game.attack_buffer = 0.16
			elif key!="fire":
				invoke(key)
			queue_redraw()
			return true
	if move_id==NONE and point.distance_to(move_center)<=radius*1.22:
		move_id = index
		move_axis = normalized_axis(point,move_center)
	elif aim_id==NONE and point.distance_to(aim_center)<=radius*1.22:
		aim_id = index
		aim_axis = normalized_axis(point,aim_center)
		remember_aim()
	elif safe.has_point(point):
		var direction: Vector3 = game.aim_at_screen(point)-game.player.position
		direction.y = 0.0
		if direction.length_squared()>0.04:
			game.aim_direction = direction.normalized()
	queue_redraw()
	return true

func drag_touch(index: int,point: Vector2) -> void:
	if index==move_id:
		move_axis = normalized_axis(point,move_center)
	elif index==aim_id:
		aim_axis = normalized_axis(point,aim_center)
		remember_aim()
	queue_redraw()

func remember_aim() -> void:
	if aim_axis.length_squared()>0.01:
		game.aim_direction = game.movement_direction(aiming()).normalized()

func end_touch(index: int) -> void:
	if index==move_id:
		move_id = NONE
		move_axis = Vector2.ZERO
	if index==aim_id:
		aim_id = NONE
		aim_axis = Vector2.ZERO
	if index==fire_id:
		fire_id = NONE
		fire_held = false
	queue_redraw()

func _input(event: InputEvent) -> void:
	if not active:
		return
	if event is InputEventScreenTouch:
		if event.pressed and not event.canceled:
			begin_touch(event.index,event.position)
		else:
			end_touch(event.index)
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		drag_touch(event.index,event.position)
		get_viewport().set_input_as_handled()
	elif not OS.has_feature("mobile") and event.device!=-1 and event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		if event.pressed:
			begin_touch(PREVIEW_FINGER,event.position)
		else:
			end_touch(PREVIEW_FINGER)
		get_viewport().set_input_as_handled()
	elif not OS.has_feature("mobile") and event.device!=-1 and event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		drag_touch(PREVIEW_FINGER,event.position)
		get_viewport().set_input_as_handled()

func movement() -> Vector2:
	return Vector2(move_axis.x,-move_axis.y)

func aiming() -> Vector2:
	return Vector2(aim_axis.x,-aim_axis.y)

func wants_fire() -> bool:
	return active and not drawer and not rally_mode and (fire_held or aim_axis.length()>0.58)

func invoke(key: String) -> void:
	if not active:
		return
	match key:
		"pause":
			game.set_paused(true)
		"menu":
			var opening = not drawer
			clear_input()
			game.attack_buffer = 0.0
			game.attack_release_required = true
			drawer = opening
		"map":
			game.hud.toggle_map()
		"run":
			sprint_latched = not sprint_latched
		"dodge":
			game.dodge_requested = true
		"weapon":
			game.armory.cycle(game)
		"reload":
			game.armory.start_reload(game)
		"upgrade":
			game.upgrade_house()
		"repair":
			game.repair_house()
		"weapon_upgrade":
			game.upgrade_bat()
		"craft":
			game.armory.craft(game)
		"ammo":
			game.armory.craft_ammo(game)
		"trap":
			game.place_trap()
		"recruit":
			game.recruit_ally()
		"policy":
			game.companions.cycle_policy()
		"rally":
			drawer = false
			rally_mode = true
			game.notify("Toca el terreno para ordenar defensa.")
		"trade1","trade2","trade3":
			game.factions.trade(game,int(key.right(1))-1)
		"night":
			game.begin_night()
			drawer = false
		"inventory":
			game.hud.open_survival()
		"rotate":
			game.build_axis = 1-game.build_axis
		"cancel_build":
			game.build_kind = -1
			drawer = false
		"zoom_in":
			game.camera_zoom = maxf(12.0,game.camera_zoom-1.5)
		"zoom_out":
			game.camera_zoom = minf(29.0,game.camera_zoom+1.5)
	queue_redraw()

func caption(rect: Rect2,value: String,highlight: bool = false) -> void:
	var font = ThemeDB.fallback_font
	var fill = Color(0.11,0.21,0.16,0.92) if highlight else Color(0.06,0.09,0.08,0.70)
	draw_rect(rect,fill)
	draw_rect(rect,Color(0.66,0.74,0.63,0.72),false,1.5)
	var fsize = maxi(16,roundi(22*scale_factor))
	draw_string(font,Vector2(rect.position.x,rect.get_center().y+fsize*0.34),value,HORIZONTAL_ALIGNMENT_CENTER,rect.size.x,fsize,Color("#ece8d6"))

func stick(center: Vector2,axis: Vector2,title: String) -> void:
	draw_circle(center,radius,Color(0.05,0.08,0.07,0.45))
	draw_arc(center,radius,0,TAU,48,Color(0.73,0.80,0.68,0.65),2.0)
	draw_circle(center+axis*radius*0.72,radius*0.40,Color(0.72,0.78,0.65,0.65))
	draw_string(ThemeDB.fallback_font,center+Vector2(-radius,radius+19*scale_factor),title,HORIZONTAL_ALIGNMENT_CENTER,radius*2,maxi(13,roundi(16*scale_factor)),Color("#e3dfcc"))

func _draw() -> void:
	if not active or buttons.is_empty():
		return
	caption(buttons["pause"],"II")
	caption(buttons["menu"],"Cerrar" if drawer else "Acción",drawer)
	caption(buttons["map"],"Mapa")
	if drawer:
		var area = Rect2(menu_buttons["upgrade"].position-Vector2(8,8),menu_buttons["cancel_build"].end-menu_buttons["upgrade"].position+Vector2(16,16))
		draw_rect(area,Color(0.035,0.05,0.045,0.96))
		var names = ["Refuerzo %dM+1" % Rules.house_cost(game.house_level),"Reparar 2M","Arma %dMet" % Rules.bat_cost(game.bat_level),"Fabricar","Munición","Trampa 3M+1","Reclutar","Aliados","Defender aquí","Colonos","Chatarreros","Errantes","Iniciar noche","Zoom +","Zoom -","Inventario","Rotar pieza","Cancelar obra"]
		var keys = menu_buttons.keys()
		for i in range(keys.size()):
			caption(menu_buttons[keys[i]],names[i])
		var note = "M = madera · Met = metal. Mejoras en la mesa." if game.phase==1 else "Noche: construcción y comercio no disponibles."
		draw_string(ThemeDB.fallback_font,Vector2(area.position.x,area.end.y+25*scale_factor),note,HORIZONTAL_ALIGNMENT_CENTER,area.size.x,maxi(14,roundi(18*scale_factor)),Color("#ece8d6"))
		return
	if rally_mode or game.build_kind>=0:
		return
	stick(move_center,move_axis,"MOVER")
	stick(aim_center,aim_axis,"APUNTAR / ATACAR")
	caption(buttons["run"],"Correr",sprint_latched)
	caption(buttons["dodge"],"Esquivar")
	caption(buttons["fire"],"Atacar",fire_held)
	caption(buttons["weapon"],"Arma")
	caption(buttons["reload"],"Recarga")
