extends RefCounted
## Separate survivor state; visited origins and actor IDs prevent respawns.
const Grid = preload("res://scripts/open_world/core/chunk_coordinates.gd")
const WorldModel = preload("res://scripts/open_world/chunk_world.gd")
const Traits = preload("res://scripts/open_world/survivors/survivor_traits.gd")
const Needs = preload("res://scripts/open_world/survivors/needs.gd")
const Decisions = preload("res://scripts/open_world/survivors/survivor_decisions.gd")
const Supplies = preload("res://scripts/open_world/survivors/supply_sites.gd")
const ZombieCombat = preload("res://scripts/open_world/population/zombie_combat.gd")
const Combat = preload("res://scripts/open_world/survivors/survivor_combat.gd")
var pending_strikes: Dictionary = {}
var lod_debts: Dictionary = {}
var lod_tick: int = 0
const FactionSystem = preload("res://scripts/open_world/factions/faction_system.gd")
var factions: FactionSystem
var world_seed: int
var active: Dictionary = {}
var dormant: Dictionary = {}
var visited: Dictionary = {}
var supplies = Supplies.new()
var attacks: Array[String] = []
var activity_clock: float = 0.0
var last_cells: Array = []

func _init(seed_value: int = 1) -> void:
	world_seed = seed_value
	factions = FactionSystem.new(seed_value)

func sync(world: WorldModel,available: Dictionary) -> void:
	var cells: Array = available.keys()
	if cells==last_cells: return
	last_cells = cells.duplicate()
	supplies.sync(world.active,available,world_seed)
	for id in active.keys():
		var cell: Vector2i = Grid.cell_at(active[id].position)
		if not available.has(cell):
			if not dormant.has(cell): dormant[cell] = {}
			active[id]["remote_at"] = world.state.simulation_time
			dormant[cell][id] = active[id]
			active.erase(id)
			pending_strikes.erase(id)
			lod_debts.erase(id)
	for cell in cells:
		if dormant.has(cell):
			for id in dormant[cell]: active[id] = dormant[cell][id]
			dormant.erase(cell)
		if visited.has(cell) or not world.active.has(cell): continue
		visited[cell] = true
		var buildings: Array = world.active[cell].buildings
		if buildings.is_empty(): continue
		var rng = RandomNumberGenerator.new()
		rng.seed = hash([world_seed,cell.x,cell.y,0x7c31])
		if rng.randf()>0.65: continue
		var building: Dictionary = buildings[0]
		var home: Vector2 = supplies.active[building.id].position
		var group: String = "group:%d:%d" % [cell.x,cell.y]
		for i in range(rng.randi_range(1,2)):
			var id: String = "human:%d:%d:%d" % [cell.x,cell.y,i]
			var position: Vector2 = home+Vector2(-building.facing.y,building.facing.x)*float(i)*0.85
			if not available.has(Grid.cell_at(position)): position = home
			active[id] = Traits.create(world_seed,id,position,home,group)
			factions.register(active[id])

func nearest_threat(world: WorldModel,p: Vector2) -> Dictionary:
	var best: Dictionary = {}
	var distance: float = 81.0
	var first: Vector2i = Grid.cell_at(p-Vector2.ONE*9.0)
	var last: Vector2i = Grid.cell_at(p+Vector2.ONE*9.0)
	for x in range(first.x,last.x+1):
		for y in range(first.y,last.y+1):
			var cell = Vector2i(x,y)
			if not world.active.has(cell): continue
			for id in world.active[cell].zombies:
				var actor: Dictionary = world.active[cell].zombies[id]
				var d: float = p.distance_squared_to(actor.position)
				if d<distance:
					best = {"id":id,"cell":cell,"position":actor.position}
					distance = d
	return best

func targets() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for id in active:
		if active[id].hp>0.0: result.append({"id":id,"position":active[id].position})
	return result

func hurt(id: String,damage: float) -> void:
	if not active.has(id) or damage<=0.0: return
	active[id].hp = maxf(0.0,float(active[id].hp)-damage)
	if active[id].hp<=0.0:
		active.erase(id)
		pending_strikes.erase(id)
		lod_debts.erase(id)
		factions.remove(id)

func step(world: WorldModel,available: Dictionary,context: Dictionary,delta: float) -> void:
	var step_dt: float = clampf(delta,0.0,0.25)
	if step_dt<=0.0: return
	lod_tick += 1
	attacks.clear()
	activity_clock -= step_dt
	var report: bool = activity_clock<=0.0
	if report: activity_clock = 0.9
	var line: Callable = context.get("line_clear",Callable())
	var steer: Callable = context.get("steer",Callable())
	var noisy: Dictionary = {}
	var human_hits: Dictionary = {}
	for id in active:
		factions.register(active[id])
	for id in active.keys():
		var actor: Dictionary = active[id]
		var dt: float = step_dt
		var p: Vector2 = actor.position
		var threat: Dictionary = nearest_threat(world,p)
		var enemy: Dictionary = factions.nearest_enemy(actor,active)
		var focus: Vector2 = context.get("focus",Vector2.INF)
		var distant: bool = bool(context.get("distance_lod",false)) and p.distance_squared_to(focus)>35.0*35.0 and threat.is_empty() and enemy.is_empty() and not pending_strikes.has(id) and actor.task not in ["fight","flee"]
		if distant:
			lod_debts[id] = minf(0.2,float(lod_debts.get(id,0.0))+step_dt)
			if posmod(hash(id),4)!=posmod(lod_tick,4): continue
			dt = lod_debts[id]
		else: dt = minf(0.25,step_dt+float(lod_debts.get(id,0.0)))
		lod_debts.erase(id)
		actor.clock += dt
		actor.cooldown = maxf(0.0,float(actor.cooldown)-dt)
		Needs.advance(actor,dt)
		if actor.hp<=0.0:
			active.erase(id)
			pending_strikes.erase(id)
			lod_debts.erase(id)
			factions.remove(id)
			continue
		Needs.consume(actor)
		if not enemy.is_empty() and (threat.is_empty() or p.distance_squared_to(enemy.position)<p.distance_squared_to(threat.position)):
			threat = enemy
		var threat_position: Vector2 = threat.get("position",Vector2.INF)
		var allies: int = 0
		for other_id in active:
			if other_id==id: continue
			var other: Dictionary = active[other_id]
			if (other.group==actor.group or factions.diplomacy.allied(actor.faction,other.faction)) and p.distance_to(other.position)<5.0:
				allies += 1
				Decisions.share(actor,other)
				Decisions.aid(actor,other)
		var decision: Dictionary = Decisions.choose(actor,threat_position,allies,supplies)
		if decision.task=="patrol" or decision.task=="scavenge":
			var trade: Dictionary = factions.trade_goal(actor,active)
			if not trade.is_empty(): decision = trade
		actor.task = decision.task
		actor.goal = decision.goal
		if actor.task!="fight": pending_strikes.erase(id)
		if actor.task=="rest" and p.distance_to(actor.goal)<1.0:
			Needs.rest(actor,dt)
		elif actor.task=="scavenge" and p.distance_to(actor.goal)<1.0:
			var resource: String = decision.resource
			if supplies.take(decision.site,resource): actor[resource] += 1
		elif actor.task=="fight" and p.distance_to(threat_position)<=Combat.REACH and (not line.is_valid() or bool(line.call(p,threat_position))):
			if pending_strikes.has(id):
				var strike: Dictionary = pending_strikes[id]
				strike.remaining -= dt
				if strike.remaining<=0.0:
					pending_strikes.erase(id)
					# A changed target or interrupted swing never redirects damage.
					if strike.target==threat.id and strike.human==bool(threat.get("human",false)):
						if strike.human:
							human_hits[threat.id] = float(human_hits.get(threat.id,0.0))+Combat.human_damage(actor.skill)
							factions.conflict_hits += 1
						else:
							ZombieCombat.hurt(world.state,threat.cell,threat.id,Combat.zombie_damage(actor.skill))
			elif actor.cooldown<=0.0:
				pending_strikes[id] = {"remaining":Combat.WINDUP,"target":threat.id,"human":bool(threat.get("human",false))}
				actor.cooldown = Combat.WINDUP+Combat.COOLDOWN
				attacks.append(id)
				world.report_activity(p,allies+1,true)
			if p.distance_squared_to(threat_position)>0.001: actor.facing = (threat_position-p).normalized()
		else:
			pending_strikes.erase(id)
			var speed: float = 3.3 if actor.task=="flee" else 1.8
			var goal: Vector2 = actor.goal
			var next: Vector2 = steer.call(p,goal,actor,speed*dt) if steer.is_valid() else p.move_toward(goal,speed*dt)
			if available.has(Grid.cell_at(next)):
				if next.distance_squared_to(p)>0.000001: actor.facing = (next-p).normalized()
				actor.position = next
		if report and actor.task!="rest":
			var cell: Vector2i = Grid.cell_at(actor.position)
			if not noisy.has(cell): noisy[cell] = {"count":0,"sum":Vector2.ZERO,"fighting":false}
			noisy[cell].count += 1
			noisy[cell].sum += actor.position
			noisy[cell].fighting = bool(noisy[cell].fighting) or actor.task=="fight"
	for id in human_hits:
		hurt(id,float(human_hits[id]))
	factions.step(active,step_dt,available)
	for cell in noisy:
		var event: Dictionary = noisy[cell]
		world.report_activity(event.sum/float(event.count),event.count,event.fighting)

func snapshot() -> Dictionary:
	return {"version":1,"seed":world_seed,"active":active.duplicate(true),"dormant":dormant.duplicate(true),"visited":visited.duplicate(true),"stores":supplies.stores.duplicate(true),"factions":factions.snapshot()}
