extends RefCounted
const Navigation = preload("res://scripts/navigation.gd")
const Arena = preload("res://scripts/arena.gd")
const MEMORY = 2.8

static func visible_candidates(game,p: Vector3,sense: float,rects: Array) -> Array[Dictionary]:
	var candidates: Array[Dictionary] = []
	var target: Vector3 = game.player.position
	if p.distance_to(target)<sense and not Navigation.blocked(p,target,rects):
		candidates.append({"actor":-1,"target":target,"hp":game.player_hp,"distance":p.distance_to(target),"role":-1})
	for i in range(game.companions.members.size()):
		var ally = game.companions.members[i]
		if ally.hp<=0.0: continue
		var pos: Vector3 = ally.node.position
		if p.distance_to(pos)<sense and not Navigation.blocked(p,pos,rects):
			candidates.append({"actor":i,"target":pos,"hp":ally.hp,"distance":p.distance_to(pos),"role":ally.role})
	return candidates

static func choose(game,e: Dictionary,p: Vector3,delta: float) -> Dictionary:
	var kind = int(e.kind)
	var sense = (10.0 if kind in [1,4,5] else (6.0 if kind in [2,3] else 7.5))*game.district.sight_factor
	var rects: Array = game.ai_navigation.all_rects()
	var target: Vector3 = game.house_contact(p)
	var actor = -2
	var best = INF
	var last = int(e.get("remembered_actor",-2))
	var candidates = visible_candidates(game,p,sense,rects)
	for candidate in candidates:
		# The heavy units pressure the refuge instead of chasing distant bait.
		if kind in [2,3] and candidate.distance>(4.0 if kind==3 else 3.0): continue
		var score = float(candidate.distance)+(0.35 if candidate.actor>=0 else 0.0)
		if candidate.actor==last and e.get("memory_clock",0.0)>0.0: score -= 0.9
		if kind==1 or kind==4:
			score -= (100.0-float(candidate.hp))*0.025
		if kind==4 and candidate.role==3: score -= 1.0
		if kind==6 and candidate.actor==-1: score -= 0.65
		# Spread pressure rather than stack every enemy onto a single survivor.
		var assigned = 0
		for other in game.enemies:
			if other.node!=e.node and other.get("remembered_actor",-2)==candidate.actor and other.get("memory_clock",0.0)>0.0:
				assigned += 1
		score += minf(2.0,float(assigned)*0.42) if kind not in [2,3] else 0.0
		if score<best:
			best = score
			actor = candidate.actor
			target = candidate.target
	if actor!=-2:
		e.memory_clock = MEMORY
		e.last_seen = target
		e.remembered_actor = actor
		return {"actor":actor,"target":target,"visible":true}
	e.memory_clock = maxf(0.0,float(e.get("memory_clock",0.0))-delta)
	if e.memory_clock>0.0 and p.distance_to(e.get("last_seen",p))>0.65:
		return {"actor":-3,"target":e.last_seen,"visible":false}
	e.remembered_actor = -2
	return {"actor":-2,"target":target,"visible":true}

static func approach(game,e: Dictionary,p: Vector3,target: Vector3,actor: int) -> Vector3:
	var kind = int(e.kind)
	var distance = p.distance_to(target)
	var rects: Array = game.ai_navigation.all_rects()
	# A fixed, alternating lane based on spawn order avoids jitter and converges
	# on the real attack target at close range. It never changes hit detection.
	if kind in [1,4] and actor>=-1 and distance>3.6:
		var direction = (target-p).normalized()
		var side = Vector3(-direction.z,0,direction.x)
		var lane = -1.0 if int(e.get("lane",0))%2==0 else 1.0
		var offset = minf(2.0,(distance-3.6)*0.55)
		var goal = Navigation.free_point(target+side*lane*offset,rects)
		if goal.distance_to(target)<2.5 and not Navigation.blocked(p,goal,rects): return goal
	# Screamers follow the assault instead of splitting away from it. Only
	# redirect while distant; they still close to attack when near the target.
	if kind==5 and actor==-2 and distance>5.0:
		var support = target
		var best = distance-1.0
		for other in game.enemies:
			if other.node==e.node or other.kind in [4,5]: continue
			var pos: Vector3 = other.node.position
			var remaining = pos.distance_to(target)
			if remaining<best and pos.distance_to(p)>3.8 and pos.distance_to(p)<10.0:
				best = remaining
				support = pos
		if support!=target:
			var goal = Navigation.free_point(support,rects)
			if not Navigation.blocked(p,goal,rects): return goal
	return target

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
