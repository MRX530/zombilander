extends RefCounted
## Same actor, same authoritative identity. One traveller at a time on the narrow stair.
const Stairs = preload("res://scripts/open_world/survival/continuous_stairs.gd")
const HumanCombat = preload("res://scripts/open_world/survivors/survivor_combat.gd")
const Combat = preload("res://scripts/open_world/population/zombie_combat.gd")
const LOWER := Vector2(Stairs.X,3.35)
const UPPER := Vector2(Stairs.X,-2.30)
var rooms: Array = []
var encounters: Array = []
var stairs: Node3D
var trip: Dictionary = {}
var scan: float = 0.0
var transfers: int = 0
var player_rid: RID
var retry: Dictionary = {}
var clock: float = 0.0
var counter: Dictionary = {}

func setup(ground,upper,lower_enc,upper_enc,link,player) -> void:
	rooms = [ground,upper]
	encounters = [lower_enc,upper_enc]
	stairs = link
	player_rid = player.get_rid()
	# Keep upper survivors in this building until they physically descend.
	upper_enc.survivors.portal_exit = UPPER
	# Ground AI cannot cross the stair treads or rails in its 2D route. The
	# front landing remains open; the stair link alone owns ascent/descent.
	lower_enc.routes.stair_block = Rect2(0.60,-1.70,1.40,4.60)
	lower_enc.routes.update(ground)

func reserved(human: bool) -> Dictionary:
	return encounters[1].survivors.reserved if human else encounters[1].reserved

func roster(floor_id: int,human: bool):
	return encounters[floor_id].survivors if human else encounters[floor_id]

func begin(floor_id: int,id: String,human: bool) -> bool:
	if not trip.is_empty() or float(retry.get(id,0.0))>clock: return false
	var source = roster(floor_id,human)
	var dest = roster(1-floor_id,human)
	if not source.members.has(id) or dest.members.size()>=dest.LIMIT or dest.reserved.has(id): return false
	var m: Dictionary = source.members[id]
	var goal: Vector2 = LOWER if floor_id==0 else UPPER
	var routes = encounters[floor_id].routes
	routes.update(rooms[floor_id])
	if not routes.free_point(goal) or routes.path(m.position,goal).is_empty(): return false
	m["vertical_managed"] = true
	m.windup = 0.0
	trip = {"id":id,"human":human,"floor":floor_id,"phase":"approach","path":routes.path(m.position,goal),"cursor":0,"stalled":0.0,"height":float(floor_id)*Stairs.RISE,"replan":0.0}
	return true

func choose(player_floor: int,humans,on_stair: bool) -> void:
	# Infected remember the player on the other level; survivors choose stairs
	# when retreating from upstairs or when supplies are only available upstairs.
	var candidates: Array = [1-player_floor,player_floor] if on_stair else [1-player_floor]
	for source_floor in candidates:
		for id in encounters[source_floor].members:
			var m: Dictionary = encounters[source_floor].members[id]
			if m.last_player and float(m.memory)>0.0:
				if begin(source_floor,id,false): return
	for id in encounters[1].survivors.members:
		var m: Dictionary = encounters[1].survivors.members[id]
		if m.mode=="retreat" or m.looted:
			if begin(1,id,true): return
	for id in encounters[0].survivors.members:
		var m: Dictionary = encounters[0].survivors.members[id]
		if not humans.active.has(id) or m.resident or m.get("visited_upper",false) or (m.looted and not m.get("no_supply",false)): continue
		var a: Dictionary = humans.active[id]
		if float(a.hp)<36.0 or float(a.fatigue)>85.0: continue
		var upper_supply: bool = false
		for c in rooms[1].containers:
			if m.resource in c.items: upper_supply = true; break
		if upper_supply and (encounters[0].survivors.supply_goal(rooms[0],encounters[0],m).is_empty() or (m.mode=="retreat" and not m.looted)):
			if begin(0,id,true): return

func position3(floor_id: int,m: Dictionary) -> Vector3:
	if m.get("vertical_managed",false) and not trip.is_empty() and trip.phase=="ramp":
		return Vector3(m.position.x,trip.height,m.position.y)
	var p: Vector2 = m.position
	var y: float = float(floor_id)*Stairs.RISE
	if floor_id==0 and encounters[0].portal_height.is_valid(): y = encounters[0].portal_height.call(p)
	return Vector3(p.x,y,p.y)

func line(a: Vector3,b: Vector3) -> bool:
	if absf(a.y-b.y)>1.10: return false
	var r = rooms[0]
	var from: Vector3 = r.to_global(a+Vector3.UP*0.90)
	var to: Vector3 = r.to_global(b+Vector3.UP*0.90)
	var query := PhysicsRayQueryParameters3D.create(from,to,1)
	query.collide_with_areas = false
	# The player capsule must not obstruct its own strike.
	query.exclude = [player_rid]
	return r.get_world_3d().direct_space_state.intersect_ray(query).is_empty()

func blocked(p: Vector3,player: Vector3,id: String) -> bool:
	if p.distance_to(player)<0.58: return true
	for floor_id in range(2):
		for human in [false,true]:
			for other in roster(floor_id,human).members:
				if other==id: continue
				if position3(floor_id,roster(floor_id,human).members[other]).distance_to(p)<0.56: return true
	return false

# Stair combat uses actual elevation, world collision and a locked target. A
# nearby opponent is temporarily owned by this same controller, so its attack
# clock is not advanced twice by the per-floor simulation.
func target_for(at: Vector3,id: String,human: bool,player: Vector3,humans) -> Dictionary:
	var reach: float = HumanCombat.REACH if human else Combat.REACH
	var best: float = reach+0.001
	var result: Dictionary = {}
	if not human and at.distance_to(player)<=reach and line(at,player):
		best = at.distance_to(player)
		result = {"id":"player","at":player}
	for f in range(2):
		for other in roster(f,not human).members:
			if other==id or (not human and not humans.active.has(other)): continue
			var m: Dictionary = roster(f,not human).members[other]
			var p: Vector3 = position3(f,m)
			var distance: float = at.distance_to(p)
			if distance>=best or not line(at,p): continue
			best = distance
			result = {"id":other,"at":p,"floor":f,"human":not human,"member":m}
	return result

func clear_counter() -> void:
	if counter.is_empty(): return
	var r = roster(counter.floor,counter.human)
	if r.members.has(counter.id):
		var m: Dictionary = r.members[counter.id]
		m.erase("vertical_engaged")
		m.erase("vertical_target")
		m.windup = 0.0
		if counter.human: m.plan_clock = 0.0
	counter.clear()

func fight(world,humans,id: String,m: Dictionary,human: bool,at: Vector3,target: Dictionary,delta: float) -> Dictionary:
	var close: bool = not target.is_empty()
	var locked: String = str(m.get("vertical_target",""))
	var hit: float = 0.0
	var started: bool = false
	var hold: bool = false
	var player_damage: float = 0.0
	if human:
		if not humans.active.has(id): return {"damage":0.0,"started":false,"hold":false}
		var a: Dictionary = humans.active[id]
		var strong: bool = float(a.hp)>=36.0 and float(a.courage)>=0.38
		m.cooldown = maxf(0.0,float(m.cooldown)-delta)
		if float(m.windup)>0.0:
			m.windup = maxf(0.0,float(m.windup)-delta)
			if float(m.windup)<=0.0:
				if close and target.id==locked: hit = HumanCombat.zombie_damage(float(a.skill))
				m.cooldown = HumanCombat.COOLDOWN
		elif close and strong and float(m.cooldown)<=0.0:
			m.windup = HumanCombat.WINDUP
			m["vertical_target"] = target.id
			m.visual.strike(0,HumanCombat.WINDUP,0.40)
			started = true
		hold = float(m.windup)>0.0 or (close and strong)
	else:
		var valid: bool = close and (float(m.windup)<=0.0 or target.id==locked)
		var result: Dictionary = Combat.tick_attack(m,Vector2(target.at.x,target.at.z) if valid else Vector2.INF,delta,func(_a,_b): return valid)
		if result.started: m["vertical_target"] = target.id
		hit = result.damage
		started = result.started
		hold = result.hold
	if close and hold:
		var facing := Vector2(target.at.x-at.x,target.at.z-at.z)
		if facing.length_squared()>0.001: m.facing = facing.normalized()
	if hit>0.0 and close:
		if target.id=="player": player_damage = hit
		elif target.human:
			humans.hurt(target.id,hit)
			if humans.active.has(target.id): target.member.visual.react_hit()
			else: roster(target.floor,true).release_one(humans,target.id)
		else:
			var z: Dictionary = target.member
			if Combat.hurt(world.state,z.cell,target.id,hit):
				if not world.active.has(z.cell) or not world.active[z.cell].zombies.has(target.id): roster(target.floor,false).retire(target.id)
				else: z.node.visual.react_hit()
	return {"damage":player_damage,"started":started,"hold":hold}

func counter_attack(world,humans,traveller: Dictionary,floor_id: int,id: String,human: bool,at: Vector3,target: Dictionary,delta: float) -> void:
	if target.is_empty() or target.id=="player": clear_counter(); return
	if not roster(target.floor,target.human).members.has(target.id): clear_counter(); return
	if target.human and (not humans.active.has(target.id) or float(humans.active[target.id].hp)<36.0 or float(humans.active[target.id].courage)<0.38): clear_counter(); return
	if counter.get("id","")!=target.id:
		clear_counter()
		counter = {"id":target.id,"floor":target.floor,"human":target.human}
		target.member.windup = 0.0
	var m: Dictionary = target.member
	m["vertical_engaged"] = true
	var victim := {"id":id,"floor":floor_id,"human":human,"member":traveller,"at":at}
	if target.at.distance_to(at)>(HumanCombat.REACH if target.human else Combat.REACH) or not line(target.at,at): victim.clear()
	var result: Dictionary = fight(world,humans,target.id,m,target.human,target.at,victim,delta)
	if not roster(target.floor,target.human).members.has(target.id): clear_counter(); return
	if target.human:
		m.node.rotation.y = rotate_toward(m.node.rotation.y,atan2(-m.facing.x,-m.facing.y),delta*6.0)
		m.visual.animate_world_actor(0.0,delta)
	else:
		var p: Vector3 = m.node.get_parent().to_local(rooms[0].to_global(target.at))
		m.node.display(p,m.facing,delta,result.started,0.0,float(m.windup)>0.0,m.windup,m.cooldown)

func finish(m: Dictionary) -> void:
	clear_counter()
	var floor_id: int = trip.floor
	var id: String = trip.id
	var source = roster(floor_id,trip.human)
	var dest = roster(1-floor_id,trip.human)
	var node: Node3D = m.node
	node.reparent(rooms[1-floor_id],true)
	node.position = Vector3(m.position.x,0,m.position.y)
	if not trip.human:
		node.target_position = node.position
		m.last_seen = m.position
		m.memory = 5.0
		m.last_player = true
		m.mode = "pursue"
	else:
		m.plan_clock = 0.0
		if floor_id==0: m.looted = false; m.mode = "search"; m["visited_upper"] = true; m["no_supply"] = false
	m.erase("vertical_managed")
	m.erase("vertical_target")
	m.path = PackedVector2Array()
	m.cursor = 0
	m.windup = 0.0
	dest.members[id] = m
	dest.reserved[id] = true
	source.members.erase(id)
	source.reserved.erase(id)
	trip.clear()
	transfers += 1

func step(world,humans,player: Vector3,player_floor: int,delta: float) -> float:
	clock += delta
	scan -= delta
	if trip.is_empty():
		if scan<=0.0:
			scan = 0.25
			for id in retry.keys():
				if float(retry[id])<=clock: retry.erase(id)
			choose(player_floor,humans,stairs.on_stair(player))
		if trip.is_empty(): return 0.0
	var floor_id: int = trip.floor
	var id: String = trip.id
	var human: bool = trip.human
	var source = roster(floor_id,human)
	if not source.members.has(id): clear_counter(); trip.clear(); return 0.0
	var m: Dictionary = source.members[id]
	if human and not humans.active.has(id): source.release_one(humans,id); clear_counter(); trip.clear(); return 0.0
	if not human and (not world.active.has(m.cell) or not world.active[m.cell].zombies.has(id)): source.retire(id); clear_counter(); trip.clear(); return 0.0
	var p: Vector2 = m.position
	var before: Vector3 = position3(floor_id,m)
	var goal: Vector2 = LOWER if floor_id==0 else UPPER
	var target: Vector2 = goal
	var damage: float = 0.0
	var started: bool = false
	var hold: bool = false
	var victim: Dictionary = target_for(before,id,human,player,humans)
	var combat: Dictionary = fight(world,humans,id,m,human,before,victim,delta)
	damage = combat.damage
	started = combat.started
	hold = combat.hold
	counter_attack(world,humans,m,floor_id,id,human,before,victim,delta)
	if not source.members.has(id): clear_counter(); trip.clear(); return damage
	if trip.phase=="approach":
		var routes = encounters[floor_id].routes
		routes.update(rooms[floor_id])
		trip.replan -= delta
		if trip.replan<=0.0:
			trip.replan = 0.4
			trip.path = routes.path(p,goal)
			trip.cursor = 0
		if not routes.clear(p,goal,0.30):
			target = p
			if trip.cursor<trip.path.size():
				target = trip.path[trip.cursor]
				if p.distance_to(target)<0.09: trip.cursor += 1
		if not hold:
			var next: Vector2 = p.move_toward(target,(1.65 if human else 1.4)*delta)
			if routes.free_point(next) and not blocked(Vector3(next.x,before.y,next.y),player,id): m.position = next
		if m.position.distance_to(goal)<0.012:
			trip.phase = "ramp"
			m.node.reparent(stairs,true)
			if not human: m.node.target_position = m.node.position
	else:
		target = UPPER if floor_id==0 else LOWER
		if not hold:
			var next: Vector2 = p.move_toward(target,(1.45 if human else 1.25)*delta)
			var y: float = Stairs.RISE*clampf((Stairs.BOTTOM-next.y)/(Stairs.BOTTOM-Stairs.TOP),0.0,1.0)
			if not blocked(Vector3(next.x,y,next.y),player,id):
				m.position = next
				trip.height = y
	var at: Vector3 = position3(floor_id,m)
	# Cancel only a blocked approach. A traveller already on the physical
	# ramp must wait, never be removed or reset to another floor.
	if trip.phase=="approach":
		trip.stalled = 0.0 if at.distance_to(before)>0.001 else float(trip.stalled)+delta
		if float(trip.stalled)>4.0 and not hold:
			m.erase("vertical_managed")
			m.erase("vertical_target")
			clear_counter()
			m.path = PackedVector2Array()
			m.cursor = 0
			retry[id] = clock+2.0
			trip.clear()
			return damage
	if m.position.distance_squared_to(p)>0.000001: m.facing = (m.position-p).normalized()
	var local: Vector3 = m.node.get_parent().to_local(rooms[0].to_global(at))
	if human:
		m.node.position = local
		m.node.rotation.y = rotate_toward(m.node.rotation.y,atan2(-m.facing.x,-m.facing.y),delta*6.0)
		m.visual.animate_world_actor(at.distance_to(before)/maxf(delta,0.001),delta)
		m.label.text = "En las escaleras"
	else:
		m.node.display(local,m.facing,delta,started,at.distance_squared_to(player),float(m.windup)>0.0,m.windup,m.cooldown)
	if trip.phase=="ramp" and m.position.distance_to(UPPER if floor_id==0 else LOWER)<0.012: finish(m)
	return damage

func strike(world,origin: Vector3,direction: Vector2,amount: float,reach: float) -> Dictionary:
	var best: float = reach+0.001
	var selected: String = ""
	var floor_id: int = 0
	var point := Vector3.ZERO
	for f in range(2):
		for id in encounters[f].members:
			var local_m: Dictionary = encounters[f].members[id]
			var at: Vector3 = position3(f,local_m)
			var offset := Vector2(at.x-origin.x,at.z-origin.z)
			var distance: float = origin.distance_to(at)
			if distance>=best or (offset.length()>0.01 and direction.normalized().dot(offset.normalized())<0.30) or not line(origin,at): continue
			best = distance; selected = id; floor_id = f; point = at
	if selected.is_empty(): return {}
	var encounter = encounters[floor_id]
	var m: Dictionary = encounter.members[selected]
	if not world.active.has(m.cell) or not world.active[m.cell].zombies.has(selected): return {}
	var killed: bool = float(world.active[m.cell].zombies[selected].hp)<=amount
	if not Combat.hurt(world.state,m.cell,selected,amount): return {}
	if killed: encounter.retire(selected)
	else: m.node.impact(rooms[0].global_basis*Vector3(direction.x,0,direction.y))
	return {"id":selected,"position":Vector2(point.x,point.z),"height":point.y,"killed":killed}
