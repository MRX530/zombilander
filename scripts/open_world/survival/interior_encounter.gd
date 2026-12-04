extends RefCounted
## An interior encounter borrows actual outdoor zombie identities. HP/death
## remain in the authoritative chunk state. No fabricated enemy or new save data.
const Routes = preload("res://scripts/open_world/survival/interior_routes.gd")
const Combat = preload("res://scripts/open_world/population/zombie_combat.gd")
const Actor = preload("res://scripts/open_world/population/zombie_actor.gd")
const Grid = preload("res://scripts/open_world/core/chunk_coordinates.gd")
const Tactics = preload("res://scripts/open_world/survival/interior_tactics.gd")
const Survivors = preload("res://scripts/open_world/survival/interior_survivors.gd")
var survivors = Survivors.new()
var sound_point: Vector2 = Vector2.INF
var sound_radius: float = 0.0
var sound_is_player: bool = true
var sound_remaining: float = 0.0
const LIMIT: int = 3
const ENTRY := Vector2(0,3.35)
const ADMISSION_RANGE: float = 2.2
var routes = Routes.new()
var members: Dictionary = {}
var reserved: Dictionary = {}
var corpses: Array[Dictionary] = []
var admission_clock: float = 0.0
var path_clock: float = 0.0
var portal_height: Callable = Callable()
var portal_exit_goal: Vector2 = Vector2.INF

func admit(world,room,entrance: Vector2,player: Vector2,line: Callable,excluded: Dictionary = {}) -> String:
	if members.size()>=LIMIT or not room.entrance_state in ["open","broken"]: return ""
	var entry: Vector2 = room.entry_point()
	if player.distance_to(entry)<0.85 or occupied(entry,0.85) or survivors.occupied(entry,0.85): return ""
	var best: Dictionary = {}
	var first: Vector2i = Grid.cell_at(entrance-Vector2.ONE*ADMISSION_RANGE)
	var last: Vector2i = Grid.cell_at(entrance+Vector2.ONE*ADMISSION_RANGE)
	for x in range(first.x,last.x+1):
		for y in range(first.y,last.y+1):
			var cell = Vector2i(x,y)
			if not world.active.has(cell): continue
			for id in world.active[cell].zombies:
				if reserved.has(id) or excluded.has(id): continue
				var zombie: Dictionary = world.active[cell].zombies[id]
				var d: float = zombie.position.distance_to(entrance)
				if d>ADMISSION_RANGE or (line.is_valid() and not line.call(zombie.position,entrance)): continue
				if float(zombie.get("memory",0.0))<=0.0 and not world.noise.audible_at(zombie.position): continue
				if best.is_empty() or d<float(best.distance) or (is_equal_approx(d,float(best.distance)) and str(id)<str(best.id)):
					best = {"id":id,"cell":cell,"distance":d}
	if best.is_empty(): return ""
	return attach_at(world,room,best.cell,best.id,entry)

func attach_at(world,room,cell: Vector2i,id: String,entry: Vector2) -> String:
	if members.size()>=LIMIT or reserved.has(id) or not world.active.has(cell) or not world.active[cell].zombies.has(id): return ""
	var actor = Actor.new()
	room.add_child(actor)
	actor.setup(posmod(hash(id),4))
	actor.visual.set_variant(4+posmod(hash(id),4))
	actor.position = Vector3(entry.x,portal_height.call(entry) if portal_height.is_valid() else 0.0,entry.y)
	members[id] = {"cell":cell,"node":actor,"position":entry,"facing":Vector2.UP,"windup":0.0,"cooldown":0.55,"path":PackedVector2Array(),"cursor":0,"last_seen":entry,"memory":2.0,"mode":"pursue","search_cursor":0,"search_bias":posmod(hash(id),7),"search_goal":entry,"wait":0.0,"attack_target":"","last_player":false}
	reserved[id] = true
	var original: Dictionary = world.active[cell].zombies[id]
	original.windup = 0.0
	original.cooldown = 0.55
	world.dirty[cell] = true
	return id

func transfer_pursuer(destination,room,from_landing: Vector2,at: Vector2) -> bool:
	if destination.members.size()>=LIMIT or not at.is_finite(): return false
	for id in members.keys():
		var member: Dictionary = members[id]
		if member.position.distance_to(from_landing)>1.6 or not bool(member.last_player) or float(member.memory)<=0.0: continue
		var node: Node3D = member.node
		node.reparent(room,false)
		node.position = Vector3(at.x,0,at.y)
		node.initialized = false
		member.position = at
		member.last_seen = at
		member.path = PackedVector2Array()
		member.cursor = 0
		member.windup = 0.0
		member.cooldown = 0.65
		destination.members[id] = member
		destination.reserved[id] = true
		members.erase(id)
		reserved.erase(id)
		return true
	return false

func occupied(p: Vector2,radius: float,exclude: String = "") -> bool:
	for id in members:
		if id!=exclude and p.distance_to(members[id].position)<radius: return true
	return false

func blocks_close(room,id: String) -> bool:
	for entry in members.values():
		var p: Vector2 = entry.position
		if room.blocks_close(id,room.to_global(Vector3(p.x,0,p.y))): return true
	return survivors.blocks_close(room,id)

func hear_at(point: Vector2,radius: float,from_player: bool = true) -> void:
	if not point.is_finite() or radius<=0.0: return
	if sound_remaining>0.0 and sound_radius>radius: return
	sound_point = point
	sound_is_player = from_player
	sound_radius = radius
	sound_remaining = 1.0

func step(world,room,player: Vector2,delta: float,humans = null) -> float:
	var previous: int = routes.rebuilds
	routes.update(room)
	sound_remaining = maxf(0.0,sound_remaining-delta)
	path_clock -= delta
	var replan: bool = path_clock<=0.0 or previous!=routes.rebuilds
	if replan: path_clock = 0.30
	var damage: float = 0.0
	for id in members.keys():
		var member: Dictionary = members[id]
		if not world.active.has(member.cell) or not world.active[member.cell].zombies.has(id):
			retire(id)
			continue
		if member.get("vertical_managed",false) or member.get("vertical_engaged",false): continue
		var p: Vector2 = member.position
		# A departing player is a route goal, not a phantom attack target.
		if portal_exit_goal.is_finite() and member.last_player and survivors.members.is_empty():
			if replan:
				member.path = routes.path(p,portal_exit_goal)
				member.cursor = 0
			var waypoint: Vector2 = p
			if routes.clear(p,portal_exit_goal,Routes.RADIUS): waypoint = portal_exit_goal
			elif int(member.cursor)<member.path.size():
				waypoint = member.path[member.cursor]
				if p.distance_to(waypoint)<0.10:
					member.cursor += 1
					if int(member.cursor)<member.path.size(): waypoint = member.path[member.cursor]
			var advance: Vector2 = p.move_toward(waypoint,1.4*delta)
			if routes.free_point(advance) and not occupied(advance,0.55,id) and advance.distance_to(player)>0.60 and advance.distance_squared_to(p)>0.000001:
				member.position = advance
				member.facing = (advance-p).normalized()
			member.windup = 0.0
			var at: Vector2 = member.position
			member.node.display(Vector3(at.x,portal_height.call(at),at.y),member.facing,delta,false,player.distance_squared_to(at),false,0.0,0.0)
			continue
		var target: Vector2 = Vector2.INF
		var victim: String = ""
		if Tactics.visible(routes,p,member.facing,player):
			target = player
			victim = "player"
		if humans!=null:
			for human_id in survivors.members:
				if survivors.members[human_id].get("vertical_managed",false): continue
				var candidate: Vector2 = survivors.members[human_id].position
				if (not target.is_finite() or p.distance_squared_to(candidate)<p.distance_squared_to(target)) and Tactics.visible(routes,p,member.facing,candidate):
					target = candidate
					victim = human_id
		if target.is_finite():
			Tactics.remember(member,target)
			member.last_player = victim=="player"
		elif sound_remaining>0.0 and Tactics.hear(routes,p,sound_point,sound_radius):
			Tactics.remember(member,sound_point)
			member.last_player = sound_is_player
		else:
			member.memory = maxf(0.0,float(member.memory)-delta)
		var aim: Vector2 = target
		var locked: String = member.attack_target
		if float(member.windup)>0.0:
			aim = player if locked=="player" else (survivors.members[locked].position if survivors.members.has(locked) and not survivors.members[locked].get("vertical_managed",false) else Vector2.INF)
			if not aim.is_finite() or not routes.clear(p,aim): aim = Vector2.INF
		var combat: Dictionary = Combat.tick_attack(member,aim,delta,func(a: Vector2,b: Vector2) -> bool: return routes.clear(a,b))
		if combat.started: member.attack_target = victim
		if float(combat.damage)>0.0:
			if locked=="player": damage += float(combat.damage)
			elif humans!=null and survivors.members.has(locked):
				humans.hurt(locked,float(combat.damage))
				if humans.active.has(locked): survivors.members[locked].visual.react_hit()
				else: survivors.release_one(humans,locked)
		if combat.hold and aim.is_finite():
			if p.distance_squared_to(aim)>0.001: member.facing = (aim-p).normalized()
		elif float(member.windup)<=0.0:
			var destination: Vector2 = member.last_seen
			if target.is_finite():
				destination = target
			elif member.mode!="pursue" or member.memory<=0.0 or p.distance_to(destination)<0.35:
				if member.mode=="pursue":
					member.mode = "wait"
					member.wait = Tactics.WAIT
					member.path = PackedVector2Array()
				if member.mode=="wait":
					member.wait = maxf(0.0,float(member.wait)-delta)
					destination = p
					if member.wait<=0.0:
						member.mode = "search"
						member.search_goal = p
				if member.mode=="search":
					if replan and (p.distance_to(member.search_goal)<0.4 or member.path.is_empty() or previous!=routes.rebuilds):
						member.search_goal = Tactics.search_goal(room,routes,member)
					destination = member.search_goal
			if replan:
				member.path = routes.path(p,destination)
				member.cursor = 0
			var goal: Vector2 = p
			if routes.clear(p,destination,Routes.RADIUS): goal = destination
			elif member.mode!="wait" and int(member.cursor)<member.path.size():
				goal = member.path[member.cursor]
				if p.distance_to(goal)<0.10:
					member.cursor += 1
					if int(member.cursor)<member.path.size(): goal = member.path[member.cursor]
			var speed: float = 0.85 if member.mode=="search" else 1.4
			var next: Vector2 = p.move_toward(goal,speed*delta)
			if next.distance_squared_to(p)>0.000001 and routes.free_point(next) and not occupied(next,0.55,id) and not survivors.occupied(next,0.55) and next.distance_to(player)>0.60:
				member.position = next
				member.facing = (next-p).normalized()
		var position: Vector2 = member.position
		member.node.display(Vector3(position.x,portal_height.call(position) if portal_height.is_valid() else 0.0,position.y),member.facing,delta,combat.started,player.distance_squared_to(position),float(member.windup)>0.0,float(member.windup),float(member.cooldown))
	for i in range(corpses.size()-1,-1,-1):
		corpses[i].remaining -= delta
		if corpses[i].remaining<=0.0:
			corpses[i].node.queue_free()
			corpses.remove_at(i)
	return damage

func strike(world,room,origin: Vector2,direction: Vector2,amount: float,reach: float) -> Dictionary:
	if direction.length_squared()<0.001: return {}
	routes.update(room)
	var best: float = reach+0.001
	var selected: String = ""
	for id in members:
		var p: Vector2 = members[id].position
		var offset: Vector2 = p-origin
		var d: float = offset.length()
		if d>=best or (d>0.01 and direction.normalized().dot(offset.normalized())<0.30) or not routes.clear(origin,p): continue
		selected = id
		best = d
	if selected.is_empty(): return {}
	var entry: Dictionary = members[selected]
	if not world.active.has(entry.cell) or not world.active[entry.cell].zombies.has(selected): return {}
	var hp: float = float(world.active[entry.cell].zombies[selected].get("hp",Combat.MAX_HP))
	if not Combat.hurt(world.state,entry.cell,selected,amount): return {}
	var result = {"id":selected,"position":entry.position,"killed":hp<=amount}
	if result.killed: retire(selected)
	else: entry.node.impact(room.global_basis*Vector3(direction.x,0,direction.y))
	return result

func retire(id: String) -> void:
	if not members.has(id): return
	var actor: Node3D = members[id].node
	if corpses.size()>=LIMIT:
		corpses.pop_front().node.queue_free()
	corpses.append({"node":actor,"remaining":actor.begin_retirement()})
	members.erase(id)
	reserved.erase(id)

func release(world,exterior_target: Vector2 = Vector2.INF,humans = null) -> void:
	if humans!=null: survivors.release(humans)
	# Surviving identities resume at the same real entrance from which they
	# entered. No indoor coordinate is ever persisted as an outdoor position.
	for id in members:
		var member: Dictionary = members[id]
		if world.active.has(member.cell) and world.active[member.cell].zombies.has(id):
			var zombie: Dictionary = world.active[member.cell].zombies[id]
			zombie.windup = 0.0
			zombie.cooldown = maxf(0.3,float(member.cooldown))
			if exterior_target.is_finite() and bool(member.last_player) and float(member.memory)>0.0:
				zombie.target = exterior_target
				zombie.memory = maxf(float(zombie.get("memory",0.0)),3.0)
			world.dirty[member.cell] = true
	members.clear()
	reserved.clear()
	corpses.clear()
