extends Control
const NONE = -999
const PREVIEW_FINGER = -100
const DEAD_ZONE = 0.09
const FIRE_START = 0.72
const FIRE_STOP = 0.48
const AIM_MEMORY_SECONDS = 0.45
var floating_sticks: bool = true
var sensitivity: float = 1.0
var auto_attack: bool = true
var aim_firing: bool = false
var aim_memory: float = 0.0
var move_origin: Vector2
var aim_origin: Vector2
var menu_page: int = 0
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
var move_zone: Rect2
var aim_zone: Rect2
var radius: float = 70.0
var buttons: Dictionary = {}
var menu_buttons: Dictionary = {}
var scale_factor: float = 1.0

func setup(controller) -> void:
	game = controller
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(on_resize)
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
	aim_firing = false
	aim_memory = 0.0
	move_origin = move_center
	aim_origin = aim_center
	fire_held = false
	sprint_latched = false
	drawer = false
	rally_mode = false
	queue_redraw()

func on_resize() -> void:
	clear_input()
	layout()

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
	radius = 76.0*scale_factor
	move_center = Vector2(safe.position.x+116*scale_factor,safe.end.y-119*scale_factor)
	aim_center = Vector2(safe.end.x-116*scale_factor,safe.end.y-119*scale_factor)
	move_origin = move_center
	aim_origin = aim_center
	move_zone = Rect2(safe.position.x,safe.end.y-242*scale_factor,252*scale_factor,242*scale_factor)
	aim_zone = Rect2(safe.end.x-222*scale_factor,safe.end.y-212*scale_factor,222*scale_factor,212*scale_factor)
	buttons.clear()
	var s = scale_factor
	var top = safe.position.y
	var cx = safe.get_center().x
	buttons["pause"] = Rect2(Vector2(cx-162*s,top),Vector2(100,76)*s)
	buttons["menu"] = Rect2(Vector2(cx-50*s,top),Vector2(100,76)*s)
	buttons["map"] = Rect2(Vector2(cx+62*s,top),Vector2(100,76)*s)
	buttons["run"] = Rect2(move_center+Vector2(-56,-188)*s,Vector2(112,76)*s)
	buttons["dodge"] = Rect2(aim_center+Vector2(-56,-188)*s,Vector2(112,76)*s)
	buttons["fire"] = Rect2(aim_center+Vector2(-218,-38)*s,Vector2(112,76)*s)
	buttons["weapon"] = Rect2(aim_center+Vector2(-218,-122)*s,Vector2(112,76)*s)
	buttons["reload"] = Rect2(aim_center+Vector2(-218,46)*s,Vector2(112,66)*s)
	layout_menu()
	queue_redraw()

func layout_menu() -> void:
	var s = scale_factor
	var width = minf(234*s,(safe.size.x-48.0)/3.0)
	var height = minf(76*s,(safe.size.y-190.0*s)/4.0)
	var cx = safe.get_center().x
	menu_buttons.clear()
	var pages = [
		["inventory","upgrade","repair","weapon_upgrade","craft","ammo","trap","recruit","night","explore","mission","next_page"],
		["policy","rally","trade1","trade2","trade3","zoom_in","zoom_out","rotate","cancel_build","autofire","floating","next_page"]
	]
	var actions: Array = pages[menu_page]
	for i in range(actions.size()):
		var col = i%3
		var row = floori(i/3.0)
		menu_buttons[actions[i]] = Rect2(Vector2(cx+(col-1.5)*(width+8)+4,safe.get_center().y+(row-2.0)*(height+8)),Vector2(width,height))

func normalized_axis(point: Vector2,center: Vector2) -> Vector2:
	var raw = (point-center)/radius*sensitivity
	var length_value = raw.length()
	if length_value<=DEAD_ZONE:
		return Vector2.ZERO
	var strength = clampf((length_value-DEAD_ZONE)/(1.0-DEAD_ZONE),0.0,1.0)
	return raw.normalized()*pow(strength,1.15)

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
				game.attack_release_required = false
				game.attack_buffer = 0.20
				aim_memory = AIM_MEMORY_SECONDS
			elif key!="fire":
				invoke(key)
			queue_redraw()
			return true
	if move_id==NONE and move_zone.has_point(point):
		move_id = index
		move_origin = point if floating_sticks else move_center
		move_axis = normalized_axis(point,move_origin)
	elif aim_id==NONE and aim_zone.has_point(point):
		aim_id = index
		aim_origin = point if floating_sticks else aim_center
		aim_axis = normalized_axis(point,aim_origin)
		remember_aim()
	queue_redraw()
	return true

func drag_touch(index: int,point: Vector2) -> void:
	if index==move_id:
		move_axis = normalized_axis(point,move_origin)
	elif index==aim_id:
		aim_axis = normalized_axis(point,aim_origin)
		remember_aim()
	queue_redraw()

func remember_aim() -> void:
	if aim_axis.length_squared()>0.005:
		game.aim_direction = game.touch_aim_direction(aiming())
		aim_memory = AIM_MEMORY_SECONDS
	var strength = aim_axis.length()
	if not auto_attack or strength<FIRE_STOP:
		aim_firing = false
	elif strength>FIRE_START and not aim_firing:
		aim_firing = true
		game.attack_release_required = false
		game.attack_buffer = 0.20

func advance(delta: float) -> void:
	if aim_id!=NONE and aim_axis.length_squared()>0.005 or fire_held:
		aim_memory = AIM_MEMORY_SECONDS
	else:
		aim_memory = maxf(0.0,aim_memory-delta)

func holds_aim() -> bool:
	return aim_memory>0.0 or aim_id!=NONE or fire_held

func end_touch(index: int) -> void:
	if index==move_id:
		move_id = NONE
		move_axis = Vector2.ZERO
		move_origin = move_center
	if index==aim_id:
		aim_id = NONE
		aim_axis = Vector2.ZERO
		aim_origin = aim_center
		aim_firing = false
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
	return active and not drawer and not rally_mode and game.build_kind<0 and (fire_held or aim_firing)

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
			menu_page = 0
			layout_menu()
		"next_page":
			menu_page = 1-menu_page
			layout_menu()
		"autofire":
			auto_attack = not auto_attack
			game.preferences.values.auto_attack = auto_attack
			game.preferences.save_file()
			aim_firing = false
			game.attack_buffer = 0.0
		"floating":
			floating_sticks = not floating_sticks
			game.preferences.values.floating = floating_sticks
			game.preferences.save_file()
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
			drawer = false
			game.hud.confirm_night()
		"explore":
			game.district.interact()
			drawer = false
		"mission":
			game.notify(game.district.mission_text()+" · "+game.district.WEATHER[game.district.weather])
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
	var fill = Color(0.20,0.35,0.24,0.82) if highlight else Color(0.045,0.07,0.06,0.52)
	var style = StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = Color(0.66,0.74,0.63,0.48)
	style.set_border_width_all(1)
	style.set_corner_radius_all(roundi(14*scale_factor))
	draw_style_box(style,rect)
	var fsize = maxi(16,roundi(22*scale_factor))
	draw_string(font,Vector2(rect.position.x,rect.get_center().y+fsize*0.34),value,HORIZONTAL_ALIGNMENT_CENTER,rect.size.x,fsize,Color("#ece8d6"))

func stick(center: Vector2,axis: Vector2,title: String) -> void:
	draw_circle(center,radius,Color(0.05,0.08,0.07,0.26))
	draw_arc(center,radius,0,TAU,48,Color(0.73,0.80,0.68,0.46),2.0)
	draw_circle(center+axis*radius*0.82,radius*0.33,Color(0.72,0.78,0.65,0.56))
	draw_string(ThemeDB.fallback_font,center+Vector2(-radius,radius+19*scale_factor),title,HORIZONTAL_ALIGNMENT_CENTER,radius*2,maxi(13,roundi(16*scale_factor)),Color("#e3dfcc"))

func _draw() -> void:
	if not active or buttons.is_empty():
		return
	caption(buttons["pause"],"II")
	caption(buttons["menu"],"Cerrar" if drawer else "Acción",drawer)
	caption(buttons["map"],"Mapa")
	if drawer:
		var area = Rect2()
		for rect in menu_buttons.values():
			area = rect if area.size==Vector2.ZERO else area.merge(rect)
		draw_rect(area.grow(10.0),Color(0.035,0.05,0.045,0.94))
		var names = {"explore":"Interactuar","mission":"Encargo","inventory":"Inventario","upgrade":"Reforzar","repair":"Reparar","weapon_upgrade":"Mejorar arma","craft":"Fabricar","ammo":"Munición","trap":"Trampa","recruit":"Reclutar","night":"Iniciar noche","policy":"Aliados","rally":"Defender aquí","trade1":"Colonos","trade2":"Chatarreros","trade3":"Errantes","zoom_in":"Zoom +","zoom_out":"Zoom -","rotate":"Rotar pieza","cancel_build":"Cancelar obra","autofire":"Autoataque: "+("Sí" if auto_attack else "No"),"floating":"Stick: "+("Libre" if floating_sticks else "Fijo"),"next_page":"Más acciones" if menu_page==0 else "Volver"}
		for key in menu_buttons:
			caption(menu_buttons[key],names[key])
		return
	if rally_mode or game.build_kind>=0:
		return
	stick(move_origin if move_id!=NONE else move_center,move_axis,"MOVER")
	stick(aim_origin if aim_id!=NONE else aim_center,aim_axis,"APUNTAR" if not auto_attack else "APUNTAR / ATACAR")
	caption(buttons["run"],"Correr",sprint_latched)
	caption(buttons["dodge"],"Esquivar")
	caption(buttons["fire"],"Atacar",fire_held)
	caption(buttons["weapon"],"Arma")
	caption(buttons["reload"],"Recarga")
