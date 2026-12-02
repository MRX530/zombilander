extends RefCounted
const Navigation = preload("res://scripts/navigation.gd")
const Arena = preload("res://scripts/arena.gd")
const MEMORY = 2.8

static func choose(game,e: Dictionary,p: Vector3,delta: float) -> Dictionary:
	var kind = int(e["kind"])
	var sense = (9.0 if kind==1 or kind==4 or kind==5 else (5.5 if kind==2 or kind==3 else 7.0))*game.district.sight_factor
	var best = INF
	var target = game.house_contact(p)
	var actor = -2
	var player_distance = p.distance_to(game.player.position)
	if player_distance<sense and not Navigation.blocked(p,game.player.position,game.ai_navigation.all_rects()):
		best = player_distance
		actor = -1
		target = game.player.position
	for i in range(game.companions.members.size()):
		var ally = game.companions.members[i]
		if ally["hp"]<=0.0:
			continue
		var pos: Vector3 = ally["node"].position
		var d = p.distance_to(pos)
		if d<sense and d+0.35<best and not Navigation.blocked(p,pos,game.ai_navigation.all_rects()):
			best = d+0.35
			actor = i
			target = pos
	# Heavy enemies prefer the building except when a survivor is close.
	if (kind==2 or kind==3) and best>3.0:
		actor = -2
		target = game.house_contact(p)
	if actor!=-2:
		e["memory_clock"] = MEMORY
		e["last_seen"] = target
		e["remembered_actor"] = actor
		return {"actor":actor,"target":target,"visible":true}
	e["memory_clock"] = maxf(0.0,float(e.get("memory_clock",0.0))-delta)
	if e["memory_clock"]>0.0 and p.distance_to(e.get("last_seen",p))>0.65:
		return {"actor":-3,"target":e["last_seen"],"visible":false}
	return {"actor":-2,"target":target,"visible":true}

static func buckets(enemies: Array) -> Dictionary:
	var cells = {}
	for i in range(enemies.size()):
		var p: Vector3 = enemies[i]["node"].position
		var cell = Vector2i(floori(p.x/2.0),floori(p.z/2.0))
		if not cells.has(cell):
			cells[cell] = []
		cells[cell].append(i)
	return cells

static func separation(enemies: Array,cells: Dictionary,index: int,p: Vector3) -> Vector3:
	var result = Vector3.ZERO
	var cell = Vector2i(floori(p.x/2.0),floori(p.z/2.0))
	for x in range(-1,2):
		for z in range(-1,2):
			for j in cells.get(cell+Vector2i(x,z),[]):
				if j==index:
					continue
				var diff: Vector3 = p-enemies[j]["node"].position
				var distance = diff.length()
				if distance>0.001 and distance<0.95:
					result += diff/distance*(0.95-distance)
				elif distance<=0.001:
					result += Vector3(0.45 if index<j else -0.45,0,0)
	return result.limit_length(1.0)
