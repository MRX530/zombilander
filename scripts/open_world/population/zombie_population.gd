extends RefCounted
const Capture = preload("res://scripts/open_world/diagnostics/performance_capture.gd")
const EntityIndex = preload("res://scripts/open_world/perception/entity_index.gd")
const Grid = preload("res://scripts/open_world/core/chunk_coordinates.gd")
const State = preload("res://scripts/open_world/persistence/chunk_state.gd")
const NoiseField = preload("res://scripts/open_world/perception/noise_field.gd")
const Senses = preload("res://scripts/open_world/perception/zombie_senses.gd")
const Coordination = preload("res://scripts/open_world/population/zombie_coordination.gd")
const Combat = preload("res://scripts/open_world/population/zombie_combat.gd")
var attacks: Array[String] = []
var damage_dealt: float = 0.0
var human_damage: Dictionary = {}
var tick_index: int = 0

# Bounded simulation: only active zombies hear and move. Existing individuals
# migrate between loaded cells; their original cell never generates replacements.
func step(state: State,noise: NoiseField,delta: float,context: Dictionary = {}) -> void:
	attacks.clear()
	damage_dealt = 0.0
	human_damage.clear()
	var step_dt: float = clampf(delta,0.0,0.25)
	if step_dt<=0.0: return
	var profiler: Capture = context.get("ai_capture")
	var timing: int = -1
	var target_index = EntityIndex.new()
	var target_by_id: Dictionary = {}
	if profiler!=null: timing = profiler.stamp()
	for candidate in context.get("humans",[]):
		target_index.put(str(candidate.id),candidate.position)
		target_by_id[str(candidate.id)] = candidate
	if profiler!=null: profiler.mark("ai.zombie.spatial_index",timing)
	var local_context: Dictionary = context.duplicate()
	var crowd := Coordination.new()
	var available: Callable = context.get("available",Callable())
	var reserved: Dictionary = context.get("interior_reserved",{})
	for cell in state.active:
		if available.is_valid() and not bool(available.call(cell)): continue
		for id in state.active[cell].zombies:
			if not reserved.has(id): crowd.register(id,state.active[cell].zombies[id])
	tick_index += 1
	var transfers: Array[Dictionary] = []
	for key in state.active.keys():
		var cell: Vector2i = key
		if available.is_valid() and not bool(available.call(cell)): continue
		var zombies: Dictionary = state.active[cell].zombies
		for id in zombies.keys():
			if context.get("interior_reserved",{}).has(id): continue
			var z: Dictionary = zombies[id]
			var p: Vector2 = z.position
			var dt: float = step_dt
			# Idle distant actors update in four staggered groups. Visible/alerted
			# or nearby-threat actors keep full rate; never delay an attack.
			if profiler!=null: timing = profiler.stamp()
			var idle: bool = bool(context.get("distance_lod",false)) and distant_idle(z,p,context,noise,target_index)
			if profiler!=null: timing = profiler.mark("ai.zombie.lod_check",timing)
			if idle:
				z["lod_debt"] = minf(0.20,float(z.get("lod_debt",0.0))+step_dt)
				if posmod(hash(id),4)!=posmod(tick_index,4): continue
				dt = float(z.lod_debt)
				z.erase("lod_debt")
			else:
				dt = minf(0.25,step_dt+float(z.get("lod_debt",0.0)))
				z.erase("lod_debt")
			if profiler!=null: timing = profiler.stamp()
			var nearby_targets: Array = []
			if float(z.get("windup",0.0))>0.0:
				var victim_id: String = str(z.get("attack_target","player"))
				if target_by_id.has(victim_id): nearby_targets.append(target_by_id[victim_id])
			else:
				for target_id in target_index.query(p,Senses.SIGHT_RANGE): nearby_targets.append(target_by_id[target_id])
			local_context["humans"] = nearby_targets
			var selected: Dictionary = Senses.select_target(z,local_context)
			if profiler!=null: timing = profiler.mark("ai.zombie.target_search",timing)
			var target: Vector2 = selected.get("position",Vector2.INF)
			var event: Dictionary = {}
			# select_target has already verified visibility except during a locked windup.
			if not selected.is_empty() and float(z.get("windup",0.0))<=0.0:
				event = {"position":target,"memory":6.0,"mode":"chase"}
				z["chase_id"] = selected.id
				z["sight_grace"] = 0.75
			else:
				z["sight_grace"] = maxf(0.0,float(z.get("sight_grace",0.0))-dt)
				if float(z.sight_grace)<=0.0:
					event = Senses.stimulus(z,noise.strongest_at(p,context.get("line_clear",Callable())),{"target":target,"line_clear":context.get("line_clear",Callable())})
			if profiler!=null: timing = profiler.mark("ai.zombie.stimulus",timing)
			var old_memory: float = float(z.memory)
			if not event.is_empty():
				z.target = event.position
				z.memory = event.memory
				z["mode"] = event.mode
			else:
				z.memory = maxf(0.0,old_memory-dt)
			if not event.is_empty() or float(z.memory)!=old_memory:
				state.dirty[cell] = true
			var line: Callable = context.get("line_clear",Callable())
			var victim: String = selected.get("id","player")
			var can_attack: bool = crowd.allowed(victim)
			if line.is_valid():
				var old_windup: float = float(z.get("windup",0.0))
				var old_cooldown: float = float(z.get("cooldown",0.0))
				var combat: Dictionary = Combat.tick_attack(z,target,dt,line,can_attack)
				if combat.started:
					attacks.append(id)
					z["attack_target"] = victim
					crowd.started(victim)
				if float(combat.damage)>0.0 and victim==String(z.get("attack_target",victim)):
					if victim=="player": damage_dealt += float(combat.damage)
					else: human_damage[victim] = float(human_damage.get(victim,0.0))+float(combat.damage)
				if old_windup!=float(z.windup) or old_cooldown!=float(z.cooldown): state.dirty[cell] = true
				if profiler!=null: timing = profiler.mark("ai.zombie.combat",timing)
				if combat.hold:
					z["mode"] = "attack"
					if target.is_finite() and p.distance_squared_to(target)>0.001: z["facing"] = (target-p).normalized()
					state.dirty[cell] = true
					continue
			if z.memory<=0.0:
				if context.is_empty() or not wander(z,id,p,dt): continue
			var goal: Vector2 = z.target
			if not selected.is_empty(): goal = crowd.approach(id,p,target,victim,can_attack,line)
			var speed: float = 0.6 if z.memory<=0.0 else 1.4
			var steer: Callable = context.get("steer",Callable())
			if profiler!=null: timing = profiler.stamp()
			var advanced_steer: Callable = context.get("advanced_steer",Callable())
			var next: Vector2 = advanced_steer.call(p,goal,z,speed*dt,"zombie:"+str(id)) if advanced_steer.is_valid() else (steer.call(p,goal,z,speed*dt) if steer.is_valid() else p.move_toward(goal,speed*dt))
			if z.memory>0.0: next = crowd.separate(id,p,next,line)
			if profiler!=null: profiler.mark("ai.zombie.navigation",timing)
			var destination: Vector2i = Grid.cell_at(next)
			var ready: bool = state.active.has(destination) and (not available.is_valid() or bool(available.call(destination)))
			if z.memory<=0.0:
				var blocked: bool = not ready or next.distance_squared_to(p)<0.000016
				z["wander_blocked"] = float(z.get("wander_blocked",0.0))+dt if blocked else 0.0
				if float(z.wander_blocked)>=1.25:
					z.erase("wander")
					z["wander_blocked"] = 0.0
					z["idle_wait"] = 0.8
			if not ready:
				state.dirty[cell] = true
				continue
			if next.distance_squared_to(p)>0.000001: z["facing"] = (next-p).normalized()
			z.position = next
			crowd.index.put(id,next)
			state.dirty[cell] = true
			if destination!=cell:
				transfers.append({"from":cell,"to":destination,"id":id,"zombie":z})
	for item in transfers:
		state.active[item.from].zombies.erase(item.id)
		state.active[item.to].zombies[item.id] = item.zombie
		state.dirty[item.from] = true
		state.dirty[item.to] = true
	noise.advance(step_dt)

func wander(z: Dictionary,id: String,p: Vector2,dt: float) -> bool:
	z.erase("chase_id")
	if z.has("wander") and p.distance_squared_to(z.wander)<0.16:
		z.erase("wander")
		z["idle_wait"] = 1.7+float(posmod(hash([id,int(z.get("wander_index",0))]),7))*0.32
	var wait: float = float(z.get("idle_wait",0.0))
	if wait>0.0:
		z["mode"] = "idle"
		z["idle_wait"] = maxf(0.0,wait-dt)
		return false
	if not z.has("wander"):
		var index: int = int(z.get("wander_index",0))+1
		var facing: Vector2 = z.get("facing",Vector2.ZERO)
		var angle: float = float(posmod(hash([id,index]),360))*PI/180.0
		if facing.length_squared()>0.01 and index%4!=0:
			angle = facing.angle()+float(posmod(hash([id,index]),111)-55)*PI/180.0
		z["wander_index"] = index
		z["wander"] = p+Vector2.from_angle(angle)*3.2
	z["mode"] = "wander"
	z.target = z.wander
	return true

func distant_idle(actor: Dictionary,p: Vector2,context: Dictionary,noise: NoiseField,target_index: EntityIndex) -> bool:
	if float(actor.memory)>0.0 or float(actor.get("windup",0.0))>0.0 or float(actor.get("cooldown",0.0))>0.0: return false
	if p.distance_squared_to(context.get("focus",Vector2.INF))<35.0*35.0: return false
	if noise.audible_at(p): return false
	if not target_index.query(p,18.0).is_empty(): return false
	return true
