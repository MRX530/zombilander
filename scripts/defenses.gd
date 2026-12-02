extends RefCounted
const Arena = preload("res://scripts/arena.gd")
const Navigation = preload("res://scripts/navigation.gd")
const CombatGeometry = preload("res://scripts/combat_geometry.gd")
const NAMES = ["Cerca","Muro","Puerta"]
const COSTS = [Vector2i(3,0),Vector2i(5,2),Vector2i(4,1)]
const HP = [45.0,100.0,70.0]
const LIMIT = 16
var entries: Array[Dictionary] = []
var next_id: int = 1
var game

func setup(controller) -> void:
	game = controller

static func half(kind: int,axis: int) -> Vector2:
	return Vector2(1.05,0.42) if axis==0 else Vector2(0.42,1.05)

func rectangles() -> Array:
	var result = []
	for e in entries:
		if not e.open:
			result.append([e.p,half(e.kind,e.axis)])
	return result

func refresh_navigation() -> void:
	game.ai_navigation.extra_rects = rectangles()
	for e in game.enemies:
		e["route_clock"] = 0.0
	for ally in game.companions.members:
		ally["waypoint"] = ally["node"].position

func create(kind: int,p: Vector3,axis: int,hp: float,opened: bool,id: int) -> void:
	var root = Node3D.new()
	game.arena.add_child(root)
	root.position = p
	root.rotation.y = PI*0.5*axis
	var color = [Color("#786044"),Color("#747776"),Color("#9b7950")][kind]
	var height = 1.0 if kind==0 else 1.5
	var panel = game.arena.box(Vector3.ZERO,Vector3(1.8,height,0.22 if kind!=1 else 0.38),color,true)
	panel.reparent(root,false)
	panel.position = Vector3(0,height*0.5,0)
	panel.visible = not opened
	var collider = panel.get_child(0) as StaticBody3D
	collider.collision_layer = 0 if opened else 1
	var label = Label3D.new()
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position.y = height+0.25
	label.font_size = 24
	label.pixel_size = 0.005
	root.add_child(label)
	var e = {"id":id,"kind":kind,"p":p,"axis":axis,"hp":hp,"open":opened,"node":root,"panel":panel,"body":collider,"label":label}
	entries.append(e)
	update_label(e)
	next_id = maxi(next_id,id+1)

func update_label(e: Dictionary) -> void:
	e.label.text = NAMES[e.kind]+(" · Abierta" if e.open else " %d/%d" % [ceili(e.hp),ceili(HP[e.kind])])
	e.panel.material_override.albedo_color = [Color("#786044"),Color("#747776"),Color("#9b7950")][e.kind].darkened((1.0-e.hp/HP[e.kind])*0.6)

func can_place(kind: int,p: Vector3,axis: int) -> bool:
	if kind<0 or kind>=NAMES.size() or axis<0 or axis>1 or entries.size()>=LIMIT or not p.is_finite() or absf(p.x)>Arena.LIMIT-3 or absf(p.z)>Arena.LIMIT-3:
		return false
	if p.distance_to(game.player.position)>5.0 or p.distance_to(game.player.position)<1.5:
		return false
	var h = half(kind,axis)
	for rect in [[Arena.HOUSE,Navigation.HOUSE_HALF],[Arena.BENCH,Navigation.BENCH_HALF]]:
		if Navigation.inside(p,rect[0],rect[1]+h+Vector2(0.25,0.25)): return false
	for rect in game.ai_navigation.world_rects:
		if Navigation.inside(p,rect[0],rect[1]+h): return false
	for center in game.district.CENTERS:
		if p.distance_to(center)<4.5: return false
	for e in entries:
		if Navigation.inside(p,e.p,half(e.kind,e.axis)+h+Vector2(0.04,0.04)): return false
	for ally in game.companions.members:
		if ally.hp>0 and Navigation.inside(ally.node.position,p,h+Vector2(0.35,0.35)): return false
	if game.FACTIONS_ENABLED:
		for camp in Arena.OUTPOSTS:
			if p.distance_to(camp)<5.0: return false
	for trap in game.traps:
		if trap.node.position.distance_to(p)<1.3: return false
	return true

func build(kind: int,point: Vector3,axis: int) -> bool:
	if game.phase!=1 or kind<0 or kind>=NAMES.size(): return false
	var p = Vector3(roundf(point.x),0,roundf(point.z))
	if not can_place(kind,p,axis):
		game.notify("Construcción: busca un punto libre cercano.")
		return false
	var cost: Vector2i = COSTS[kind]
	if game.wood<cost.x or game.metal<cost.y:
		game.notify("Faltan materiales.")
		return false
	game.wood -= cost.x
	game.metal -= cost.y
	create(kind,p,axis,HP[kind],false,next_id)
	refresh_navigation()
	game.survival.gain("craft",5)
	return true

func nearest(p: Vector3,radius: float = 2.8) -> int:
	var best = -1
	for i in range(entries.size()):
		var d = p.distance_to(entries[i].p)
		if d<radius:
			radius = d
			best = i
	return best

func toggle_gate(p: Vector3) -> bool:
	var i = nearest(p)
	if i<0 or entries[i].kind!=2: return false
	var e = entries[i]
	if e.open:
		if Navigation.inside(game.player.position,e.p,half(e.kind,e.axis)+Vector2(0.35,0.35)): return false
		for actor in game.companions.members+game.enemies:
			if actor.hp>0 and Navigation.inside(actor.node.position,e.p,half(e.kind,e.axis)+Vector2(0.35,0.35)): return false
	e.open = not e.open
	e.panel.visible = not e.open
	e.body.collision_layer = 0 if e.open else 1
	update_label(e)
	refresh_navigation()
	return true

func repair(p: Vector3) -> bool:
	var i = nearest(p)
	if game.phase!=1 or i<0 or game.wood<2 or entries[i].hp>=HP[entries[i].kind]: return false
	game.wood -= 2
	entries[i].hp = minf(HP[entries[i].kind],entries[i].hp+30.0)
	update_label(entries[i])
	return true

func dismantle(p: Vector3) -> bool:
	var index = nearest(p)
	if game.phase!=1 or index<0: return false
	var e = entries[index]
	var cost: Vector2i = COSTS[e.kind]
	game.wood += floori(cost.x*0.5*e.hp/HP[e.kind])
	game.metal += floori(cost.y*0.5*e.hp/HP[e.kind])
	e.body.collision_layer = 0
	e.node.queue_free()
	entries.remove_at(index)
	refresh_navigation()
	return true

func blocking(a: Vector3,b: Vector3) -> int:
	var nearest_index = -1
	var distance = INF
	for i in range(entries.size()):
		var e = entries[i]
		if not e.open and Navigation.segment_hits(a,b,e.p,half(e.kind,e.axis)):
			var d = a.distance_to(e.p)
			if d<distance:
				distance = d
				nearest_index = i
	return nearest_index

func ray_distance(origin: Vector3,direction: Vector3,maximum: float) -> float:
	var distance = maximum
	for e in entries:
		if not e.open:
			distance = minf(distance,CombatGeometry.rect_entry(origin,direction,e.p,half(e.kind,e.axis),distance))
	return distance

func hurt(index: int,amount: float) -> void:
	if index<0 or index>=entries.size() or amount<=0: return
	var e = entries[index]
	e.hp = maxf(0.0,e.hp-amount)
	if e.hp<=0:
		e.body.collision_layer = 0
		e.node.queue_free()
		entries.remove_at(index)
		refresh_navigation()
	else:
		update_label(e)

func snapshot() -> Array:
	var result = []
	for e in entries:
		result.append({"id":e.id,"kind":e.kind,"p":e.p,"axis":e.axis,"hp":e.hp,"open":e.open})
	return result

static func valid_snapshot(data) -> bool:
	if not data is Array or data.size()>LIMIT: return false
	var ids = []
	for e in data:
		if not e is Dictionary or not e.get("id") is int or e.id<1 or e.id>1000000 or e.id in ids: return false
		ids.append(e.id)
		if not e.get("kind") is int or e.kind<0 or e.kind>=NAMES.size(): return false
		if not e.get("axis") is int or e.axis<0 or e.axis>1: return false
		if not e.get("p") is Vector3 or not e.p.is_finite() or absf(e.p.x)>Arena.LIMIT-3 or absf(e.p.z)>Arena.LIMIT-3 or absf(e.p.y)>0.01: return false
		if not (e.get("hp") is int or e.get("hp") is float) or not is_finite(float(e.hp)) or e.hp<=0 or e.hp>HP[e.kind]: return false
		if not e.get("open") is bool or (e.open and e.kind!=2): return false
	return true

func restore(data: Array) -> void:
	for e in data:
		create(e.kind,e.p,e.axis,e.hp,e.open,e.id)
	refresh_navigation()
