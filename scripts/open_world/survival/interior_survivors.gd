extends RefCounted
## A bounded adapter of already-materialized survivors, never a second population.
const Visual = preload("res://scripts/character_visual.gd")
const HumanCombat = preload("res://scripts/open_world/survivors/survivor_combat.gd")
const ZombieCombat = preload("res://scripts/open_world/population/zombie_combat.gd")
const LIMIT: int = 2
const ENTRY := Vector2(0,3.35)
var members: Dictionary = {}
var reserved: Dictionary = {}
var retry: Dictionary = {}
var clock: float = 0.0
var portal_exit: Vector2 = Vector2.INF
var portal_height: Callable = Callable()

func admit(humans,room,encounter,site: String,entrance: Vector2,player: Vector2,line: Callable,excluded: Dictionary = {}) -> String:
	if members.size()>=LIMIT or room.entrance_state not in ["open","broken"]: return ""
	var entry: Vector2 = room.entry_point()
	if player.distance_to(entry)<0.85 or encounter.occupied(entry,0.85) or occupied(entry,0.85): return ""
	var best: String = ""
	var distance: float = 1.85
	for id in humans.active:
		if reserved.has(id) or excluded.has(id) or float(retry.get(id,0.0))>clock: continue
		var actor: Dictionary = humans.active[id]
		if actor.hp<=0.0: continue
		var d: float = actor.position.distance_to(entrance)
		if d>=distance or (line.is_valid() and not line.call(actor.position,entrance)): continue
		var plan: Dictionary = humans.scheduler.plans.get(id,{})
		var seeking: bool = actor.task=="scavenge" and (plan.get("site","")==site or actor.goal.distance_to(entrance)<1.0)
		var escaping: bool = actor.task=="flee"
		var home: bool = actor.task in ["return_home","rest"] and actor.home.distance_to(entrance)<1.0
		if not seeking and not escaping and not home: continue
		best = id
		distance = d
	if best.is_empty(): return ""
	return attach(humans,room,best,entry,false)

func attach(humans,room,id: String,at: Vector2,resident: bool) -> String:
	if members.size()>=LIMIT or reserved.has(id) or not humans.active.has(id): return ""
	var best: String = id
	var body := Node3D.new()
	room.add_child(body)
	body.position = Vector3(at.x,portal_height.call(at) if portal_height.is_valid() else 0.0,at.y)
	var visual := Visual.new()
	body.add_child(visual)
	visual.configure_world_human(posmod(hash(best),4))
	var label := Label3D.new()
	label.position.y = 1.95
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 24
	label.pixel_size = 0.006
	label.text = "Superviviente"
	label.modulate = Color("#c7ddc2")
	body.add_child(label)
	var actor: Dictionary = humans.active[best]
	var resource: String = "water" if float(actor.thirst)>=float(actor.hunger) else "food"
	members[best] = {"node":body,"visual":visual,"label":label,"position":at,"goal":at,"path":PackedVector2Array(),"cursor":0,"plan_clock":0.0,"windup":0.0,"cooldown":0.0,"target":"","mode":"search","resource":resource,"slot":"","elapsed":0.0,"looted":false,"facing":Vector2.UP,"resident":resident,"home":at}
	reserved[best] = true
	humans.pending_strikes.erase(best)
	humans.scheduler.remove(best)
	return best

func materialize_residents(humans,room,encounter,site: String,entrance: Vector2,player: Vector2,occupation) -> void:
	encounter.routes.update(room)
	var ids: Array = humans.active.keys()
	ids.sort()
	for id in ids:
		if members.size()>=LIMIT: break
		if not occupation.eligible_resident(humans.active[id],entrance,site): continue
		var found: bool = false
		for zone in room.zones:
			var rect: Rect2 = zone.rect
			for sample in [Vector2(0.5,0.5),Vector2(0.25,0.25),Vector2(0.75,0.75),Vector2(0.25,0.75),Vector2(0.75,0.25)]:
				var at: Vector2 = rect.position+rect.size*sample
				if not encounter.routes.free_point(at) or at.distance_to(player)<1.25 or at.distance_to(room.entry_point())<0.9 or occupied(at,0.85): continue
				if not attach(humans,room,id,at,true).is_empty(): found = true
				if found: break
			if found: break

func occupied(p: Vector2,radius: float,exclude: String = "") -> bool:
	for id in members:
		if id!=exclude and p.distance_to(members[id].position)<radius: return true
	return false

func blocks_close(room,id: String) -> bool:
	for entry in members.values():
		var p: Vector2 = entry.position
		if room.blocks_close(id,room.to_global(Vector3(p.x,0,p.y))): return true
	return false

func release_one(humans,id: String) -> void:
	if not members.has(id): return
	var node = members[id].node
	if is_instance_valid(node): node.queue_free()
	members.erase(id)
	reserved.erase(id)
	retry[id] = clock+18.0
	if humans.active.has(id):
		humans.active[id].cooldown = maxf(0.4,float(humans.active[id].cooldown))
		humans.scheduler.remove(id)

func release(humans) -> void:
	for id in members.keys(): release_one(humans,id)
	retry.clear()

func nearest_zombie(encounter,p: Vector2) -> String:
	var best: String = ""
	var distance: float = 5.5
	for id in encounter.members:
		if encounter.members[id].get("vertical_managed",false): continue
		var at: Vector2 = encounter.members[id].position
		var d: float = p.distance_to(at)
		if d<distance and encounter.routes.clear(p,at):
			best = id
			distance = d
	return best

func supply_goal(room,encounter,member: Dictionary) -> Dictionary:
	var p: Vector2 = member.position
	var best: Dictionary = {}
	var distance: float = INF
	for container in room.containers:
		if member.resource not in container.items: continue
		var at := Vector2(container.at.x,container.at.z)
		var half := Vector2(container.size.x,container.size.z)*0.5
		for axis in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
			var face: Vector2 = at+axis*(half.x if axis.x!=0.0 else half.y)
			var goal: Vector2 = face+axis*0.55
			if not encounter.routes.free_point(goal) or not encounter.routes.clear(goal,face+axis*0.02): continue
			var d: float = p.distance_to(goal)
			if d>=distance or encounter.routes.path(p,goal).is_empty(): continue
			distance = d
			best = {"goal":goal,"slot":container.slot}
	return best

func step(humans,world,room,encounter,site: String,player: Vector2,delta: float) -> void:
	clock += delta
	for id in retry.keys():
		if float(retry[id])<=clock: retry.erase(id)
	for id in members.keys():
		if not humans.active.has(id):
			release_one(humans,id)
			continue
		var actor: Dictionary = humans.active[id]
		var member: Dictionary = members[id]
		if member.get("vertical_managed",false) or member.get("vertical_engaged",false): continue
		var p: Vector2 = member.position
		member.elapsed += delta
		member.cooldown = maxf(0.0,float(member.cooldown)-delta)
		member.plan_clock -= delta
		var threat: String = nearest_zombie(encounter,p)
		var weak: bool = float(actor.hp)<36.0 or float(actor.fatigue)>85.0
		var desired: String = "shelter" if member.resident else ("retreat" if weak or member.looted or float(member.elapsed)>28.0 else "search")
		if not threat.is_empty(): desired = ("shelter" if member.resident else "retreat") if weak or float(actor.courage)<0.38 else "defend"
		if desired!=member.mode:
			member.mode = desired
			member.plan_clock = 0.0
			member.windup = 0.0
		var goal: Vector2 = room.entry_point()
		var target: Vector2 = Vector2.INF
		if not threat.is_empty(): target = encounter.members[threat].position
		if member.mode=="shelter":
			goal = member.home
			if threat.is_empty(): actor.fatigue = maxf(0.0,float(actor.fatigue)-delta*2.0)
		elif member.mode=="defend":
			goal = target
		elif member.mode=="search":
			if member.plan_clock<=0.0:
				var choice: Dictionary = supply_goal(room,encounter,member)
				member.goal = choice.get("goal",room.entry_point())
				member.slot = choice.get("slot","")
				if member.slot.is_empty():
					member.mode = "retreat"
					member.looted = true
					member["no_supply"] = true
			goal = member.goal
			if not member.slot.is_empty() and p.distance_to(goal)<0.32:
				if humans.supplies.take(site,member.resource): actor[member.resource] += 1
				member.looted = true
				member.mode = "retreat"
				goal = room.entry_point()
				member.plan_clock = 0.0
		if member.mode=="retreat" and portal_exit.is_finite():
			goal = portal_exit if room.entrance_state in ["open","broken"] else room.entry_point()
		var can_strike: bool = target.is_finite() and p.distance_to(target)<=HumanCombat.REACH and encounter.routes.clear(p,target)
		var attacking: bool = false
		if float(member.windup)>0.0:
			member.windup = maxf(0.0,float(member.windup)-delta)
			if float(member.windup)<=0.0:
				if can_strike and threat==member.target:
					var infected: Dictionary = encounter.members[threat]
					if ZombieCombat.hurt(world.state,infected.cell,threat,HumanCombat.zombie_damage(float(actor.skill))):
						if not world.active.has(infected.cell) or not world.active[infected.cell].zombies.has(threat): encounter.retire(threat)
						else: infected.node.visual.react_hit()
				member.cooldown = HumanCombat.COOLDOWN
		elif can_strike and float(member.cooldown)<=0.0 and (member.mode in ["defend","retreat","shelter"]):
			member.target = threat
			member.windup = HumanCombat.WINDUP
			member.visual.strike(0,HumanCombat.WINDUP,0.40)
			attacking = true
			encounter.hear_at(p,4.5,false)
		var moving: bool = false
		if not can_strike and float(member.windup)<=0.0:
			if member.plan_clock<=0.0:
				member.path = encounter.routes.path(p,goal)
				member.cursor = 0
				member.plan_clock = 0.45
			var next_goal: Vector2 = p
			if encounter.routes.clear(p,goal,0.30): next_goal = goal
			elif int(member.cursor)<member.path.size():
				next_goal = member.path[member.cursor]
				if p.distance_to(next_goal)<0.10:
					member.cursor += 1
					if int(member.cursor)<member.path.size(): next_goal = member.path[member.cursor]
			var next: Vector2 = p.move_toward(next_goal,(2.25 if member.mode=="retreat" else 1.55)*delta)
			if next.distance_squared_to(p)>0.000001 and encounter.routes.free_point(next) and not encounter.occupied(next,0.56) and not occupied(next,0.56,id) and next.distance_to(player)>0.60:
				member.position = next
				member.facing = (next-p).normalized()
				moving = true
		elif target.is_finite() and p.distance_squared_to(target)>0.001:
			member.facing = (target-p).normalized()
		var at: Vector2 = member.position
		if not portal_exit.is_finite() and member.mode=="retreat" and at.distance_to(room.entry_point())<0.26 and room.entrance_state in ["open","broken"] and not can_strike:
			release_one(humans,id)
			continue
		var body: Node3D = member.node
		body.position = Vector3(at.x,portal_height.call(at) if portal_height.is_valid() else 0.0,at.y)
		var facing: Vector2 = member.facing
		body.rotation.y = rotate_toward(body.rotation.y,atan2(-facing.x,-facing.y),delta*6.0)
		member.label.text = {"defend":"Defendiéndose","retreat":"Retirándose","search":"Buscando suministros","shelter":"En su refugio"}.get(member.mode,"Superviviente")
		member.visual.animate_world_actor(at.distance_to(p)/maxf(delta,0.001) if moving else 0.0,delta)
		member.visual.apply_animation_lod(player.distance_squared_to(at),delta,attacking)
