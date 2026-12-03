extends RefCounted
## An interior encounter borrows actual outdoor zombie identities. HP/death
## remain in the authoritative chunk state. No fabricated enemy or new save data.
const Routes = preload("res://scripts/open_world/survival/interior_routes.gd")
const Combat = preload("res://scripts/open_world/population/zombie_combat.gd")
const Actor = preload("res://scripts/open_world/population/zombie_actor.gd")
const Grid = preload("res://scripts/open_world/core/chunk_coordinates.gd")
const LIMIT: int = 3
const ENTRY := Vector2(0,3.35)
const ADMISSION_RANGE: float = 2.2
var routes = Routes.new()
var members: Dictionary = {}
var reserved: Dictionary = {}
var corpses: Array[Dictionary] = []
var admission_clock: float = 0.0
var path_clock: float = 0.0

func admit(world,room,entrance: Vector2,player: Vector2,line: Callable) -> String:
	if members.size()>=LIMIT or not room.entrance_state in ["open","broken"]: return ""
	if player.distance_to(ENTRY)<0.85 or occupied(ENTRY,0.85): return ""
	var best: Dictionary = {}
	var first: Vector2i = Grid.cell_at(entrance-Vector2.ONE*ADMISSION_RANGE)
	var last: Vector2i = Grid.cell_at(entrance+Vector2.ONE*ADMISSION_RANGE)
	for x in range(first.x,last.x+1):
		for y in range(first.y,last.y+1):
			var cell = Vector2i(x,y)
			if not world.active.has(cell): continue
			for id in world.active[cell].zombies:
				if reserved.has(id): continue
				var zombie: Dictionary = world.active[cell].zombies[id]
				var d: float = zombie.position.distance_to(entrance)
				if d>ADMISSION_RANGE or (line.is_valid() and not line.call(zombie.position,entrance)): continue
				if float(zombie.get("memory",0.0))<=0.0 and not world.noise.audible_at(zombie.position): continue
				if best.is_empty() or d<float(best.distance) or (is_equal_approx(d,float(best.distance)) and str(id)<str(best.id)):
					best = {"id":id,"cell":cell,"distance":d}
	if best.is_empty(): return ""
	var id: String = best.id
	var actor = Actor.new()
	room.add_child(actor)
	actor.setup(posmod(hash(id),4))
	actor.visual.set_variant(4+posmod(hash(id),4))
	actor.position = Vector3(ENTRY.x,0,ENTRY.y)
	members[id] = {"cell":best.cell,"node":actor,"position":ENTRY,"facing":Vector2.UP,"windup":0.0,"cooldown":0.55,"path":PackedVector2Array(),"cursor":0}
	reserved[id] = true
	var original: Dictionary = world.active[best.cell].zombies[id]
	original.windup = 0.0
	original.cooldown = 0.55
	world.dirty[best.cell] = true
	return id

func occupied(p: Vector2,radius: float,exclude: String = "") -> bool:
	for id in members:
		if id!=exclude and p.distance_to(members[id].position)<radius: return true
	return false

func blocks_close(room,id: String) -> bool:
	for entry in members.values():
		var p: Vector2 = entry.position
		if room.blocks_close(id,room.to_global(Vector3(p.x,0,p.y))): return true
	return false

func step(world,room,player: Vector2,delta: float) -> float:
	var previous: int = routes.rebuilds
	routes.update(room)
	path_clock -= delta
	var replan: bool = path_clock<=0.0 or previous!=routes.rebuilds
	if replan: path_clock = 0.30
	var damage: float = 0.0
	for id in members.keys():
		var member: Dictionary = members[id]
		if not world.active.has(member.cell) or not world.active[member.cell].zombies.has(id):
			retire(id)
			continue
		var p: Vector2 = member.position
		var combat: Dictionary = Combat.tick_attack(member,player,delta,func(a: Vector2,b: Vector2) -> bool: return routes.clear(a,b))
		damage += float(combat.damage)
		if combat.hold:
			if p.distance_squared_to(player)>0.001: member.facing = (player-p).normalized()
		else:
			if replan or int(member.cursor)>=member.path.size():
				# Limit expensive searches to periodic ticks when no path exists.
				if replan:
					member.path = routes.path(p,player)
					member.cursor = 0
			var goal: Vector2 = p
			if routes.clear(p,player,Routes.RADIUS): goal = player
			elif int(member.cursor)<member.path.size():
				goal = member.path[member.cursor]
				if p.distance_to(goal)<0.10:
					member.cursor += 1
					if int(member.cursor)<member.path.size(): goal = member.path[member.cursor]
			var next: Vector2 = p.move_toward(goal,1.4*delta)
			if next.distance_squared_to(p)>0.000001 and routes.free_point(next) and not occupied(next,0.55,id) and next.distance_to(player)>0.60:
				member.position = next
				member.facing = (next-p).normalized()
		var position: Vector2 = member.position
		member.node.display(Vector3(position.x,0,position.y),member.facing,delta,combat.started,player.distance_squared_to(position),float(member.windup)>0.0)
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
	else: entry.node.visual.react_hit()
	return result

func retire(id: String) -> void:
	if not members.has(id): return
	var actor: Node3D = members[id].node
	actor.initialized = false
	actor.visual.reset_animation_lod()
	actor.visual.begin_death()
	corpses.append({"node":actor,"remaining":1.15})
	members.erase(id)
	reserved.erase(id)

func release(world) -> void:
	# Surviving identities resume at the same real entrance from which they
	# entered. No indoor coordinate is ever persisted as an outdoor position.
	for id in members:
		var member: Dictionary = members[id]
		if world.active.has(member.cell) and world.active[member.cell].zombies.has(id):
			var zombie: Dictionary = world.active[member.cell].zombies[id]
			zombie.windup = 0.0
			zombie.cooldown = maxf(0.3,float(member.cooldown))
			world.dirty[member.cell] = true
	members.clear()
	reserved.clear()
	corpses.clear()
