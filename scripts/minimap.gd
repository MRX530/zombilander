extends Control
const Arena = preload("res://scripts/arena.gd")
var game
var elapsed: float = 0.0

func setup(controller) -> void:
	game = controller
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(true)

func _process(delta: float) -> void:
	elapsed += delta
	if elapsed>=0.12:
		elapsed = 0.0
		queue_redraw()

func map_position(p: Vector3,area: Rect2) -> Vector2:
	var uv = Vector2(p.x,p.z)/(Arena.LIMIT*2.0)+Vector2(0.5,0.5)
	return area.position+Vector2(clampf(uv.x,0,1)*area.size.x,clampf(uv.y,0,1)*area.size.y)

func _draw() -> void:
	if game==null or game.player==null:
		return
	draw_rect(Rect2(Vector2.ZERO,size),Color(0.055,0.075,0.073,0.90))
	draw_rect(Rect2(Vector2.ZERO,size),Color("#687d71"),false,1.0)
	var font = ThemeDB.fallback_font
	draw_string(font,Vector2(9,17),"DISTRITO",HORIZONTAL_ALIGNMENT_LEFT,-1,11,Color("#dbd9c7"))
	var area = Rect2(Vector2(8,26),Vector2(size.x-16,size.y-34))
	draw_rect(area,Color("#29372d"))
	for i in range(1,6):
		var x = area.position.x+area.size.x*float(i)/6.0
		var y = area.position.y+area.size.y*float(i)/6.0
		draw_line(Vector2(x,area.position.y),Vector2(x,area.end.y),Color("#394a3c"),1.0)
		draw_line(Vector2(area.position.x,y),Vector2(area.end.x,y),Color("#394a3c"),1.0)
	var house_center = map_position(Arena.HOUSE,area)
	var house_size = Vector2(6.0,5.0)*area.size/(Arena.LIMIT*2.0)
	draw_rect(Rect2(house_center-house_size*0.5,house_size),Color("#c4ad7b"))
	draw_circle(map_position(Arena.BENCH,area),3.0,Color("#efd69b"))
	for i in range(Arena.OUTPOSTS.size()):
		var point = map_position(Arena.OUTPOSTS[i],area)
		var reputation = game.factions.reputation[i]
		var color = Color("#82c8e0") if reputation>=30 else (Color("#df7666") if reputation<=-25 else Color("#d1b27c"))
		var influence = game.factions.territory_radius(i)*area.size.x/(Arena.LIMIT*2.0)
		draw_circle(point,influence,Color(color.r,color.g,color.b,0.14))
		draw_arc(point,influence,0,TAU,24,Color(color.r,color.g,color.b,0.55),1.0)
		draw_circle(point,4.0,color)
		draw_string(font,point+Vector2(7,4),str(i+1),HORIZONTAL_ALIGNMENT_LEFT,-1,11,color)
	for i in range(game.district.sites.size()):
		var site = game.district.sites[i]
		var spot = map_position(site.p,area)
		var color = Color("#e4d397") if game.district.visited[i] else Color("#7b8478")
		draw_rect(Rect2(spot-Vector2(3,3),Vector2(6,6)),color)
		if game.district.mission_state==0 and game.district.mission_site==i:
			draw_arc(spot,6.0,0,TAU,16,Color("#e8cc70"),1.5)
	if is_instance_valid(game.district.event_node) and game.phase==1:
		draw_circle(map_position(game.district.event_node.position,area),4.0,Color("#9dd3a0"))
	for pickup in game.pickups:
		draw_circle(map_position(pickup["node"].position,area),1.2,Color("#a99c70"))
	for defense in game.defenses.entries:
		var spot = map_position(defense.p,area)
		var half = Vector2(3,1) if defense.axis==0 else Vector2(1,3)
		draw_rect(Rect2(spot-half,half*2),Color("#8bba9b") if not defense.open else Color("#b9a476"))
	for trap in game.traps:
		draw_circle(map_position(trap["node"].position,area),2.0,Color("#c3a0d4"))
	for member in game.companions.members:
		if member["hp"]>0.0:
			draw_circle(map_position(member["node"].position,area),3.0,Color("#80d4f1"))
	for enemy in game.enemies:
		draw_circle(map_position(enemy["node"].position,area),4.0 if enemy["kind"]==3 else 2.7,Color("#ed705f"))
	if game.companions.policy==1:
		var rally_point = map_position(game.companions.rally,area)
		draw_arc(rally_point,5.0,0,TAU,20,Color("#d6d4f9"),1.5)
		draw_line(rally_point-Vector2(3,0),rally_point+Vector2(3,0),Color("#d6d4f9"),1.0)
		draw_line(rally_point-Vector2(0,3),rally_point+Vector2(0,3),Color("#d6d4f9"),1.0)
	var player_point = map_position(game.player.position,area)
	var direction = -game.player.global_basis.z
	var forward = Vector2(direction.x,direction.z).normalized()
	var side = Vector2(-forward.y,forward.x)
	var arrow = PackedVector2Array([player_point+forward*6.0,player_point-forward*4.0+side*3.5,player_point-forward*4.0-side*3.5])
	draw_colored_polygon(arrow,Color("#fff8df"))
	draw_rect(area,Color("#7a8877"),false,1.0)
	draw_string(font,Vector2(area.end.x-11,area.position.y+12),"N",HORIZONTAL_ALIGNMENT_LEFT,-1,11,Color("#dfdfc9"))
