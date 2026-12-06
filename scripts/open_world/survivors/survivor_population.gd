extends RefCounted
## Separate survivor state; visited origins and actor IDs prevent respawns.
const Economy = preload("res://scripts/open_world/survivors/refuge_economy.gd")
const Mission = preload("res://scripts/open_world/survivors/supply_mission.gd")
const PopulationPolicy = preload("res://scripts/open_world/survivors/population_policy.gd")
const Capture = preload("res://scripts/open_world/diagnostics/performance_capture.gd")
const Strategy = preload("res://scripts/open_world/factions/collective_strategy.gd")
const Jobs = preload("res://scripts/open_world/survivors/survivor_jobs.gd")
const Cooperation = preload("res://scripts/open_world/survivors/survivor_cooperation.gd")
const Tactics = preload("res://scripts/open_world/survivors/survivor_tactics.gd")
const Utility = preload("res://scripts/open_world/survivors/survivor_utility.gd")
const HumanSenses = preload("res://scripts/open_world/perception/human_senses.gd")
const Scheduler = preload("res://scripts/open_world/survivors/decision_scheduler.gd")
const EntityIndex = preload("res://scripts/open_world/perception/entity_index.gd")
const Grid = preload("res://scripts/open_world/core/chunk_coordinates.gd")
const WorldModel = preload("res://scripts/open_world/chunk_world.gd")
const Traits = preload("res://scripts/open_world/survivors/survivor_traits.gd")
const Needs = preload("res://scripts/open_world/survivors/needs.gd")
const Decisions = preload("res://scripts/open_world/survivors/survivor_decisions.gd")
const Supplies = preload("res://scripts/open_world/survivors/supply_sites.gd")
const ZombieCombat = preload("res://scripts/open_world/population/zombie_combat.gd")
const Combat = preload("res://scripts/open_world/survivors/survivor_combat.gd")
var entity_index = EntityIndex.new()
var scheduler = Scheduler.new()
var perception = HumanSenses.new()
var cooperation = Cooperation.new()
var jobs = Jobs.new()
var strategy = Strategy.new()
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
const Profile = preload("res://scripts/open_world/generation/finite_world.gd")
const Roster = preload("res://scripts/open_world/survivors/settlement_residents.gd")
var roster: Roster
var resident_assignments: Dictionary = {}
var pending_cells: Array[Vector2i] = []
var last_roster_builds: int = 0

func _init(seed_value: int = 1,world_profile: Profile = null) -> void:
	world_seed = seed_value
	factions = FactionSystem.new(seed_value)
	roster = Roster.new(seed_value,world_profile)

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
			resident_assignments.erase(id)
	pending_cells.clear()
	for cell in cells:
		if world.active.has(cell) and (not visited.has(cell) or dormant.has(cell)): pending_cells.append(cell)
	pending_cells.sort_custom(func(a: Vector2i,b: Vector2i) -> bool: return a.x<b.x or (a.x==b.x and a.y<b.y))
	process_pending(world,available)

## Cold generation only on streaming changes or existing 0.9s activity cadence.
## Whole-cell initial population is committed atomically; visited prevents respawn.
func process_pending(world: WorldModel,available: Dictionary,budget: int = -1) -> void:
	var limit: int = (1 if OS.has_feature("mobile") else 2) if budget<0 else maxi(0,budget)
	last_roster_builds = 0
	var start: int = roster.builds
	var completed: int = 0
	while not pending_cells.is_empty() and completed<25:
		var cell: Vector2i = pending_cells[0]
		if not available.has(cell) or not world.active.has(cell):
			pending_cells.pop_front()
			continue
		var buildings: Array[Dictionary] = []
		buildings.assign(world.active[cell].buildings)
		var required: Dictionary = {}
		if not visited.has(cell):
			var membership: Dictionary = world.active[cell].get("settlement_membership",{})
			if not world.active[cell].has("settlement_membership"): membership = roster.catalog.memberships(buildings)
			for sid in membership.values():
				if sid!="": required[sid] = true
		for id in dormant.get(cell,{}):
			var origin: Dictionary = Roster.origin_of(id)
			if origin.is_empty(): continue
			var origin_buildings: Array[Dictionary] = buildings if origin.cell==cell else roster.catalog.layout.describe(origin.cell)
			var sid: String = roster.settlement_candidate(id,origin_buildings)
			if sid!="": required[sid] = true
		var ready: bool = true
		for sid in required:
			if roster.plans.has(sid): continue
			if roster.builds-start>=limit:
				ready = false
				break
			roster.plan(sid)
		if not ready: break
		pending_cells.pop_front()
		completed += 1
		if dormant.has(cell):
			for id in dormant[cell]:
				active[id] = dormant[cell][id]
				bind_resident(active[id],roster.assignment(id))
			dormant.erase(cell)
		if visited.has(cell): continue
		visited[cell] = true
		spawn_cell(cell,buildings,required,available)
	last_roster_builds = roster.builds-start

func bind_resident(actor: Dictionary,assignment: Dictionary) -> void:
	if assignment.is_empty() or bool(actor.get("relocated",false)): return
	resident_assignments[actor.id] = assignment
	var old: Vector2 = actor.home
	actor.home = assignment.home
	if actor.goal==old: actor.goal = assignment.home

func spawn_cell(cell: Vector2i,buildings: Array[Dictionary],required: Dictionary,available: Dictionary) -> void:
	if buildings.is_empty(): return
	var group: String = "group:%d:%d" % [cell.x,cell.y]
	var first: Dictionary = buildings[0]
	var home: Vector2 = Supplies.entrance(first)
	var assignments: Dictionary = {}
	for sid in required:
		for id in roster.plans.get(sid,{}):
			var r: Dictionary = roster.plans[sid][id]
			if r.cell==cell: assignments[id] = r
	var count := roster.legacy_count(cell,buildings)
	var budget := count+assignments.size()
	var region = roster.catalog.layout.profile
	var sparse: bool = region!=null and region.population_revision>=2
	if sparse:
		var supported: bool = bool(first.get("faction_presence",true))
		var hill := posmod(hash([world_seed,cell,0x832c]),100)
		if not supported and hill<68: return
		var shelter := int(first.get("settlement_priority",1))
		budget = 2 if shelter>=3 and hill<35 else 1
		count = mini(count,1) if assignments.is_empty() else 0
	if region!=null and region.population_revision>=3:
		budget = PopulationPolicy.budget(world_seed,cell,buildings,not assignments.is_empty())
		if budget==0: return
		count = 1 if assignments.is_empty() else 0
	# Preserve IDs and keep already materialized residents outside this budget.
	for i in range(mini(count,budget)):
		var id: String = Roster.actor_id(cell,i)
		var position: Vector2 = home+Vector2(-first.facing.y,first.facing.x)*float(i)*0.85
		if not available.has(Grid.cell_at(position)): position = home
		active[id] = Traits.create(world_seed,id,position,home,group)
		factions.register(active[id])
		bind_resident(active[id],assignments.get(id,{}))
	# New finite initial slots only in never-visited cells. No initial supplies
	# on additional residents; they must obtain existing finite building stocks.
	var planned: Array = assignments.keys()
	if sparse:
		planned.sort_custom(func(a: String,b: String) -> bool:
			if assignments[a].job=="merchant" and assignments[b].job!="merchant": return true
			if assignments[b].job=="merchant" and assignments[a].job!="merchant": return false
			return a<b)
	var spawned := mini(count,budget)
	for id in planned:
		if spawned>=budget: break
		var r: Dictionary = assignments[id]
		if active.has(id) or (r.legacy and not sparse): continue
		spawned += 1
		var position: Vector2 = r.spawn if available.has(Grid.cell_at(r.spawn)) else r.home
		active[id] = Traits.create(world_seed,id,position,r.home,group)
		active[id].food = 0
		active[id].water = 0
		factions.register(active[id])
		bind_resident(active[id],r)

## Living, already materialized members only. Unvisited slots are not actors.
func residents_of(settlement_id: String) -> Array[String]:
	var result: Array[String] = []
	for id in roster.plan(settlement_id):
		if factions.membership.members.has(id): result.append(id)
	return result

func settlement_of(actor_id: String) -> String:
	if not factions.membership.members.has(actor_id): return ""
	if active.has(actor_id) and bool(active[actor_id].get("relocated",false)): return ""
	if resident_assignments.has(actor_id): return resident_assignments[actor_id].settlement
	return str(roster.assignment(actor_id).get("settlement",""))

func job_of(actor_id: String) -> String:
	if not factions.membership.members.has(actor_id): return ""
	if active.has(actor_id) and bool(active[actor_id].get("relocated",false)): return active[actor_id].role
	if resident_assignments.has(actor_id): return resident_assignments[actor_id].job
	return str(roster.assignment(actor_id).get("job",""))


func nearest_threat(world: WorldModel,p: Vector2,visible: Callable = Callable(),excluded: Dictionary = {}) -> Dictionary:
	var best: Dictionary = {}
	var distance: float = 81.0
	var first: Vector2i = Grid.cell_at(p-Vector2.ONE*9.0)
	var last: Vector2i = Grid.cell_at(p+Vector2.ONE*9.0)
	for x in range(first.x,last.x+1):
		for y in range(first.y,last.y+1):
			var cell = Vector2i(x,y)
			if not world.active.has(cell): continue
			for id in world.active[cell].zombies:
				if excluded.has(id): continue
				var actor: Dictionary = world.active[cell].zombies[id]
				if actor.has("continuous_residency"): continue
				var d: float = p.distance_squared_to(actor.position)
				if d<distance and (not visible.is_valid() or bool(visible.call(actor.position))):
					best = {"id":id,"cell":cell,"position":actor.position}
					distance = d
	return best

func visible_enemies(world: WorldModel,actor: Dictionary,visible: Callable) -> Array[Vector2]:
	var result: Array[Vector2] = []
	var p: Vector2 = actor.position
	var first: Vector2i = Grid.cell_at(p-Vector2.ONE*9.0)
	var last: Vector2i = Grid.cell_at(p+Vector2.ONE*9.0)
	for x in range(first.x,last.x+1):
		for y in range(first.y,last.y+1):
			var cell = Vector2i(x,y)
			if not world.active.has(cell): continue
			for z in world.active[cell].zombies.values():
				if not z.has("continuous_residency") and p.distance_squared_to(z.position)<81.0 and (not visible.is_valid() or bool(visible.call(z.position))): result.append(z.position)
	for id in entity_index.query(p,9.0):
		if id==actor.id: continue
		var other: Dictionary = active[id]
		if factions.diplomacy.hostile(actor.faction,other.faction) and (not visible.is_valid() or bool(visible.call(other.position))): result.append(other.position)
	return result

func targets(excluded: Dictionary = {}) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for id in active:
		if not excluded.has(id) and not PopulationPolicy.indoors(active[id]) and active[id].hp>0.0: result.append({"id":id,"position":active[id].position})
	return result

## Transfer a single living actor between simulation representations.
## No spawn, no cloning, no needs reset. Presented cells only.
func receive_migrant(actor: Dictionary,cell: Vector2i) -> bool:
	if not last_cells.has(cell) or active.has(actor.id): return false
	active[actor.id] = actor
	bind_resident(actor,roster.assignment(actor.id))
	scheduler.remove(actor.id)
	return true

func send_migrant(id: String,cell: Vector2i,now: float) -> bool:
	if not active.has(id) or last_cells.has(cell): return false
	var actor: Dictionary = active[id]
	if not dormant.has(cell): dormant[cell] = {}
	if dormant[cell].has(id): return false
	actor["remote_at"] = now
	dormant[cell][id] = actor
	active.erase(id)
	resident_assignments.erase(id)
	scheduler.remove(id)
	entity_index.remove(id)
	pending_strikes.erase(id)
	lod_debts.erase(id)
	return true

func shelter_enabled() -> bool:
	return roster.catalog.layout.profile!=null and roster.catalog.layout.profile.population_revision>=3

func shelter_step(actor: Dictionary,dt: float,hour: float,reserved: Dictionary = {}) -> void:
	actor.clock += dt
	actor.cooldown = maxf(0.0,float(actor.cooldown)-dt)
	Needs.advance(actor,dt,shelter_enabled())
	Needs.consume(actor)
	Needs.rest(actor,dt,shelter_enabled())
	var site: String = actor.get("sheltered_site","")
	if actor.hp<=0.0: return
	for resource in ["food","water"]:
		if int(actor[resource])==0 and float(actor.hunger if resource=="food" else actor.thirst)>=55.0 and supplies.take(site,resource):
			actor[resource] += 1
	Economy.exchange_at_home(actor,site,supplies.stores)
	if not reserved.has(actor.id) and PopulationPolicy.can_leave(actor,hour):
		actor.erase("sheltered_site")
		actor.task = "patrol"
		scheduler.remove(actor.id)

func enter_shelter(actor: Dictionary,hour: float,excluded_site: String) -> bool:
	if not shelter_enabled() or not PopulationPolicy.wants_shelter(actor,hour) or actor.position.distance_to(actor.home)>1.05: return false
	var site: String = Economy.home_site(self,actor)
	if site.is_empty(): site = supplies.entry_nearby(actor.home,1.0)
	if site.is_empty() or site==excluded_site or not supplies.active.has(site): return false
	if actor.home.distance_to(supplies.active[site].position)>1.4: return false
	actor["sheltered_site"] = site
	actor.task = "rest"
	actor.goal = actor.home
	pending_strikes.erase(actor.id)
	scheduler.remove(actor.id)
	entity_index.remove(actor.id)
	return true

## Pre-initialize one real, unseen sector, then hand it to the existing
## data-only remote simulator. No scene instantiation or player-relative spawn.
func seed_remote(world: WorldModel,cell: Vector2i,prepared: Dictionary = {}) -> bool:
	if not shelter_enabled() or not world.permits(cell) or world.state.known.has(cell) or visited.has(cell): return false
	
	# No presenter observes this temporary cell. Streaming still builds the full parcel plan.
	if prepared.is_empty():
		world.load_cell(cell,false,roster.catalog.layout)
	else:
		world.state.install_generated(cell,prepared.data)
		for sid in prepared.plans:
			roster.install_plan(sid,prepared.plans[sid])
	if not world.active.has(cell): return false
	var buildings: Array[Dictionary] = []
	buildings.assign(world.active[cell].buildings)
	var membership: Dictionary = world.active[cell].get("settlement_membership",{})
	if not world.active[cell].has("settlement_membership"): membership = roster.catalog.memberships(buildings)
	var required: Dictionary = {}
	for sid in membership.values():
		if sid!="":
			required[sid] = true
			roster.plan(sid)
	var remote_stock = Supplies.new()
	remote_stock.stores = supplies.stores
	remote_stock.sync(world.active,{cell:true},world_seed)
	supplies.stores = remote_stock.stores
	visited[cell] = true
	var before: Dictionary = {}
	for id in active: before[id] = true
	spawn_cell(cell,buildings,required,{cell:true})
	for id in active.keys():
		if before.has(id): continue
		var actor: Dictionary = active[id]
		actor["remote_at"] = world.state.simulation_time
		var at: Vector2i = Grid.cell_at(actor.position)
		if at!=cell:
			actor.position = Vector2(cell)*Grid.CHUNK_SIZE+Vector2(16,16)
		if not dormant.has(cell): dormant[cell] = {}
		dormant[cell][id] = actor
		active.erase(id)
		resident_assignments.erase(id)
	world.unload_cell(cell)
	return true

func hurt(id: String,damage: float) -> void:
	if not active.has(id) or damage<=0.0: return
	active[id].hp = maxf(0.0,float(active[id].hp)-damage)
	if active[id].hp<=0.0:
		active.erase(id)
		scheduler.remove(id)
		perception.remove(id)
		entity_index.remove(id)
		pending_strikes.erase(id)
		lod_debts.erase(id)
		resident_assignments.erase(id)
		factions.remove(id)

func step(world: WorldModel,available: Dictionary,context: Dictionary,delta: float) -> void:
	var step_dt: float = clampf(delta,0.0,0.25)
	if step_dt<=0.0: return
	var profiler: Capture = context.get("ai_capture")
	var timing: int = -1
	if profiler!=null: timing = profiler.stamp()
	lod_tick += 1
	attacks.clear()
	activity_clock -= step_dt
	var report: bool = activity_clock<=0.0
	last_roster_builds = 0
	if report:
		activity_clock = 0.9
		if not pending_cells.is_empty(): process_pending(world,available)
	var line: Callable = context.get("line_clear",Callable())
	var steer: Callable = context.get("steer",Callable())
	var noisy: Dictionary = {}
	var human_hits: Dictionary = {}
	if profiler!=null: timing = profiler.mark("ai.human.pending_roster",timing)
	for id in active:
		factions.register(active[id])
	if profiler!=null: profiler.mark("ai.human.registration",timing)
	if profiler!=null: timing = profiler.stamp()
	var inside: Dictionary = context.get("interior_humans",{})
	var outside: Dictionary = active.duplicate()
	for id in inside: outside.erase(id)
	for id in outside.keys():
		if PopulationPolicy.indoors(outside[id]): outside.erase(id)
	entity_index.rebuild(outside)
	var stagger: bool = bool(context.get("stagger_decisions",false))
	if stagger: scheduler.begin(outside.keys(),step_dt)
	var realistic: bool = bool(context.get("human_perception",false))
	var weighted: bool = bool(context.get("utility_decisions",false))
	var tactical: bool = bool(context.get("tactical_combat",false))
	var cooperative: bool = bool(context.get("cooperative_ai",false))
	if cooperative: cooperation.begin(outside,step_dt)
	var functional_jobs: bool = bool(context.get("functional_jobs",false))
	if functional_jobs: jobs.prune(active)
	var collective: bool = bool(context.get("collective_ai",false))
	if collective: strategy.step(outside,resident_assignments,supplies,cooperation.reports,step_dt)
	if realistic: perception.prune(active)
	if profiler!=null: profiler.mark("ai.human.spatial_index",timing)
	for id in active.keys():
		if not active.has(id): continue
		var actor: Dictionary = active[id]
		if actor.has("continuous_residency"): continue
		if inside.has(id):
			actor.clock += step_dt
			Needs.advance(actor,step_dt,shelter_enabled())
			Needs.consume(actor)
			if actor.hp<=0.0: hurt(id,1.0)
			continue
		if PopulationPolicy.indoors(actor):
			shelter_step(actor,step_dt,float(context.get("hour",12.0)),inside)
			if actor.hp<=0.0: hurt(id,1.0)
			continue
		var dt: float = step_dt
		var p: Vector2 = actor.position
		if profiler!=null: timing = profiler.stamp()
		var visible: Callable = Callable()
		if realistic:
			var facing: Vector2 = actor.get("facing",Vector2.ZERO)
			visible = func(target: Vector2) -> bool: return HumanSenses.sees(p,target,facing,line)
		var threat: Dictionary = nearest_threat(world,p,visible,context.get("interior_reserved",{}))
		if profiler!=null: timing = profiler.mark("ai.human.zombie_search",timing)
		var enemy: Dictionary = factions.nearest_enemy(actor,active,entity_index.query(p,9.0),visible)
		if profiler!=null: profiler.mark("ai.human.enemy_search",timing)
		if not enemy.is_empty() and (threat.is_empty() or p.distance_squared_to(enemy.position)<p.distance_squared_to(threat.position)):
			threat = enemy
		if cooperative and not threat.is_empty(): cooperation.publish(actor,threat)
		if realistic: threat = perception.observe(id,threat,step_dt)
		if cooperative and threat.is_empty(): threat = cooperation.receive(actor,active,entity_index,factions.diplomacy,line)
		var focus: Vector2 = context.get("focus",Vector2.INF)
		var distant: bool = bool(context.get("distance_lod",false)) and p.distance_squared_to(focus)>35.0*35.0 and threat.is_empty() and enemy.is_empty() and not pending_strikes.has(id) and actor.task not in ["fight","flee"]
		if distant:
			lod_debts[id] = minf(0.2,float(lod_debts.get(id,0.0))+step_dt)
			if posmod(hash(id),4)!=posmod(lod_tick,4): continue
			dt = lod_debts[id]
		else: dt = minf(0.25,step_dt+float(lod_debts.get(id,0.0)))
		lod_debts.erase(id)
		if profiler!=null: timing = profiler.stamp()
		actor.clock += dt
		actor.cooldown = maxf(0.0,float(actor.cooldown)-dt)
		Needs.advance(actor,dt,shelter_enabled())
		if actor.hp<=0.0:
			active.erase(id)
			outside.erase(id)
			scheduler.remove(id)
			perception.remove(id)
			entity_index.remove(id)
			pending_strikes.erase(id)
			lod_debts.erase(id)
			resident_assignments.erase(id)
			factions.remove(id)
			continue
		Needs.consume(actor)
		if profiler!=null: timing = profiler.mark("ai.human.needs",timing)
		var threat_position: Vector2 = threat.get("position",Vector2.INF)
		var allies: int = 0
		var support: float = 0.0
		var old_plan: Dictionary = scheduler.plans.get(id,{}) if stagger else {}
		if inside.has(old_plan.get("patient","")) or inside.has(old_plan.get("partner","")):
			scheduler.remove(id)
			old_plan = {}
		var assignment: Dictionary = resident_assignments.get(id,{})
		var urgent: bool = false
		var situation: String = ""
		if not threat.is_empty():
			if bool(threat.get("remembered",false)):
				situation = "memory"
			else:
				situation = ("human:" if bool(threat.get("human",false)) else "zombie:")+str(threat.get("id",""))
			# Crossing critical combat thresholds must never wait for a cached plan.
			situation += ":weak" if float(actor.hp)<=35.0 or float(actor.fatigue)>=85.0 else ":ready"
		elif actor.task in ["fight","flee"] or pending_strikes.has(id):
			urgent = true
		if cooperative and old_plan.get("task","")=="assist":
			var patient_id: String = old_plan.get("patient","")
			urgent = urgent or not active.has(patient_id) or (active.has(patient_id) and float(active[patient_id].hp)>=75.0)
		if functional_jobs and old_plan.get("task","")=="trade":
			urgent = urgent or not active.has(old_plan.get("partner",""))
		if stagger and not old_plan.is_empty():
			var previous_task: String = old_plan.task
			if previous_task=="scavenge":
				var site: String = old_plan.site
				urgent = urgent or (not shelter_enabled() and not supplies.active.has(site)) or int(supplies.stores.get(site,{}).get(old_plan.resource,0))<=0
			urgent = urgent or (float(actor.fatigue)>85.0 and previous_task!="rest") or (previous_task=="rest" and float(actor.fatigue)<=20.0)
			urgent = urgent or (previous_task=="patrol" and p.distance_squared_to(old_plan.goal)<0.49 and assignment.is_empty())
			if weighted:
				urgent = urgent or (previous_task=="investigate" and threat.is_empty())
				urgent = urgent or (previous_task!="scavenge" and ((actor.food==0 and actor.hunger>=90.0) or (actor.water==0 and actor.thirst>=90.0)))
		var replan: bool = not stagger or scheduler.should_plan_tactical(id,urgent,situation)
		# Cooperation and combat readiness remain live; only expensive routine/trade selection is cached.
		for other_id in entity_index.query(p,5.0):
			if other_id==id: continue
			var other: Dictionary = active[other_id]
			if (other.group==actor.group or factions.diplomacy.allied(actor.faction,other.faction)) and p.distance_to(other.position)<5.0:
				allies += 1
				if tactical and other.task!="flee" and float(other.hp)>35.0: support += Tactics.strength(other)
				# Skip expensive line tests when sharing cannot transfer anything.
				# Aid keeps its legacy path when cooperation is disabled.
				if Decisions.can_share(actor,other) and (not cooperative or not line.is_valid() or bool(line.call(p,other.position))):
					Decisions.share(actor,other)
				if not cooperative: Decisions.aid(actor,other,str(resident_assignments.get(id,{}).get("job",actor.role)))
		if profiler!=null: timing = profiler.mark("ai.human.allies_share_aid",timing)
		var decision: Dictionary = old_plan
		if replan:
			if weighted:
				var trade_option: Dictionary = {}
				if assignment.is_empty() and not threat_position.is_finite() and ((actor.water==0 and actor.food>=2) or (actor.food==0 and actor.water>=2)):
					trade_option = factions.trade_goal(actor,active,entity_index.query(p,10.0))
				decision = Utility.choose(actor,threat_position,allies,supplies,assignment,float(context.get("hour",12.0)),old_plan,trade_option)
			else:
				decision = Decisions.choose(actor,threat_position,allies,supplies,assignment,float(context.get("hour",12.0)))
			if tactical and not threat.is_empty() and not bool(threat.get("remembered",false)):
				var forces: Array[Vector2] = visible_enemies(world,actor,visible)
				var can_escape: Callable = func(goal: Vector2) -> bool: return available.has(Grid.cell_at(goal))
				decision = Tactics.choose(actor,threat_position,forces,support,line,can_escape)
			# A remembered position is not a live target. Investigate or flee, never hit it.
			if bool(threat.get("remembered",false)) and decision.task=="fight":
				decision = {"task":"investigate","goal":threat_position}
			if profiler!=null: timing = profiler.mark("ai.human.decision_supply",timing)
			if not weighted and assignment.is_empty() and (decision.task=="patrol" or decision.task=="scavenge"):
				var trade: Dictionary = factions.trade_goal(actor,active,entity_index.query(p,10.0))
				if not trade.is_empty(): decision = trade
			if profiler!=null: timing = profiler.mark("ai.human.trade_search",timing)
			if functional_jobs and threat.is_empty() and not assignment.is_empty() and decision.task not in ["rest","return_home"]:
				var job_trade: Dictionary = {}
				if assignment.job=="merchant": job_trade = factions.trade_goal(actor,active,entity_index.query(p,10.0))
				var group_plan: Dictionary = strategy.for_actor(actor,assignment) if collective else {}
				var work: Dictionary = jobs.choose(actor,assignment,supplies,job_trade,float(context.get("hour",12.0)),group_plan)
				if not work.is_empty(): decision = work
			if cooperative and threat.is_empty() and str(assignment.get("job",actor.role))=="medic" and float(actor.cooldown)<=0.0:
				var assistance: Dictionary = cooperation.patient(actor,active,entity_index,factions.diplomacy)
				if not assistance.is_empty() and (float(actor.hunger)<90.0 and float(actor.thirst)<90.0): decision = assistance
			if shelter_enabled() and threat.is_empty() and not PopulationPolicy.wants_shelter(actor,float(context.get("hour",12.0))):
				var home: String = Economy.home_site(self,actor)
				Economy.exchange_at_home(actor,home,supplies.stores)
				var delivery: Dictionary = Economy.return_plan(self,actor)
				if not delivery.is_empty() and decision.task not in ["fight","flee","assist","rest"]: decision = delivery
				elif decision.task in ["patrol","watch","inspect"]:
					var communal: Dictionary = Economy.local_supply(self,actor)
					if not communal.is_empty(): decision = communal
				var mission: Dictionary = Mission.current(actor,supplies.stores)
				if not mission.is_empty() and decision.task not in ["rest","return_home","fight","flee","assist"]:
					decision = {"task":"scavenge","goal":mission.goal,"site":mission.site,"resource":mission.resource}
				elif decision.task=="scavenge" and mission.is_empty():
					Mission.assign(actor,decision.site,decision.resource,decision.goal)
			# Personal shortages take priority over optional work and delivery.
			if shelter_enabled() and threat.is_empty() and Needs.urgent_supply(actor):
				var resource: String = Needs.preferred_resource(actor)
				var site: String = supplies.nearest(p,resource)
				if not site.is_empty():
					decision = {"task":"scavenge","goal":supplies.active[site].position,"site":site,"resource":resource}
					Mission.assign(actor,site,resource,decision.goal)
			if stagger: scheduler.remember(id,decision)
		else:
			if profiler!=null: timing = profiler.mark("ai.human.cached_decision",timing)
		# Keep pursuit/aim tied to the current observed target every tick; only
		# the costly choice of fight versus flee is cached.
		if decision.task=="fight" and threat_position.is_finite() and not bool(threat.get("remembered",false)):
			decision.goal = threat_position
		elif decision.task=="investigate" and threat_position.is_finite():
			decision.goal = threat_position
		if cooperative:
			if decision.task=="assist" and active.has(decision.patient):
				cooperation.claim(decision.patient,id)
				decision.goal = active[decision.patient].position
			else: cooperation.release(id)
		if functional_jobs and decision.task=="trade" and active.has(decision.get("partner","")):
			decision.goal = active[decision.partner].position
		actor.task = decision.task
		actor.goal = decision.goal
		if threat.is_empty() and enter_shelter(actor,float(context.get("hour",12.0)),str(context.get("interior_site",""))):
			outside.erase(id)
			continue
		if shelter_enabled() and threat.is_empty() and PopulationPolicy.wants_shelter(actor,float(context.get("hour",12.0))) and actor.task in ["patrol","watch","inspect","return_home","rest"]:
			actor.task = "return_home"
			actor.goal = actor.home
		if not assignment.is_empty() and actor.task in ["patrol","watch","inspect"] and not available.has(Grid.cell_at(actor.goal)):
			actor.goal = assignment.home
		if actor.task!="fight": pending_strikes.erase(id)
		if cooperative and actor.task=="assist" and active.has(decision.patient) and p.distance_squared_to(actor.goal)<=4.0 and (not line.is_valid() or bool(line.call(p,actor.goal))):
			if Decisions.aid(actor,active[decision.patient],str(assignment.get("job",actor.role))):
				cooperation.treatments += 1
				cooperation.release(id)
				if stagger: scheduler.remove(id)
		elif functional_jobs and actor.task=="deliver" and p.distance_squared_to(actor.goal)<1.0:
			jobs.deliver(actor,decision,supplies)
			if stagger: scheduler.remove(id)
		elif functional_jobs and actor.task=="inspect" and p.distance_squared_to(decision.goal)<1.0:
			jobs.inspect(actor)
			if stagger: scheduler.remove(id)
		elif functional_jobs and actor.task=="watch" and p.distance_squared_to(actor.goal)<0.49:
			actor.facing = Vector2.from_angle(float(actor.clock)*0.6+float(posmod(hash(id),360)))
		elif functional_jobs and actor.task=="trade" and active.has(decision.get("partner","")) and p.distance_squared_to(actor.goal)<=5.76 and (not line.is_valid() or bool(line.call(p,actor.goal))):
			if factions.exchange_now(actor,active[decision.partner]): jobs.trades += 1
			if stagger: scheduler.remove(id)
		elif actor.task=="rest" and p.distance_to(actor.goal)<1.0:
			Needs.rest(actor,dt,shelter_enabled())
		elif actor.task=="scavenge" and p.distance_to(actor.goal)<1.0:
			var resource: String = decision.resource
			if supplies.take(decision.site,resource):
				actor[resource] += 1
				if shelter_enabled(): Economy.consider_relocation(self,actor,decision.site,decision.goal)
				if actor.get("supply_mission",{}).get("site","")==decision.site and actor.supply_mission.resource==resource: actor.erase("supply_mission")
			if stagger: scheduler.invalidate(id)
		elif actor.task=="fight" and not bool(threat.get("remembered",false)) and p.distance_to(threat_position)<=Combat.REACH and (not line.is_valid() or bool(line.call(p,threat_position))):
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
			var traveling: bool = shelter_enabled() and threat.is_empty() and actor.task in ["scavenge","return_home"] and not available.has(Grid.cell_at(goal))
			if traveling:
				var from_cell: Vector2i = Grid.cell_at(p)
				var next_sector: Vector2i = Mission.next_cell(world,from_cell,Grid.cell_at(goal),available,true)
				if next_sector!=from_cell:
					goal = (Vector2(next_sector)+Vector2(0.5,0.5))*Grid.CHUNK_SIZE
					var direct: Vector2 = p.move_toward(goal,speed*dt)
					var crossing: Vector2i = Grid.cell_at(direct)
					if crossing!=from_cell and not available.has(crossing) and world.changed.has(crossing) and (not line.is_valid() or bool(line.call(p,direct))):
						actor.position = direct
						actor.facing = p.direction_to(direct)
						if send_migrant(id,crossing,world.state.simulation_time):
							outside.erase(id)
							continue
			var next: Vector2 = steer.call(p,goal,actor,speed*dt) if steer.is_valid() else p.move_toward(goal,speed*dt)
			if profiler!=null: timing = profiler.mark("ai.human.navigation_inclusive",timing)
			if available.has(Grid.cell_at(next)):
				if next.distance_squared_to(p)>0.000001: actor.facing = (next-p).normalized()
				actor.position = next
				entity_index.put(id,next)
		if profiler!=null: profiler.mark("ai.human.action_remainder",timing)
		if report and actor.task!="rest":
			var cell: Vector2i = Grid.cell_at(actor.position)
			if not noisy.has(cell): noisy[cell] = {"count":0,"sum":Vector2.ZERO,"fighting":false}
			noisy[cell].count += 1
			noisy[cell].sum += actor.position
			noisy[cell].fighting = bool(noisy[cell].fighting) or actor.task=="fight"
	for id in human_hits:
		hurt(id,float(human_hits[id]))
	if profiler!=null: timing = profiler.stamp()
	for id in human_hits:
		if not active.has(id): outside.erase(id)
	factions.step(outside,step_dt,available,entity_index if collective else null)
	if profiler!=null: profiler.mark("ai.human.factions_step",timing)
	for cell in noisy:
		var event: Dictionary = noisy[cell]
		world.report_activity(event.sum/float(event.count),event.count,event.fighting)

func snapshot() -> Dictionary:
	return {"version":1,"seed":world_seed,"active":active.duplicate(true),"dormant":dormant.duplicate(true),"visited":visited.duplicate(true),"stores":supplies.stores.duplicate(true),"factions":factions.snapshot()}
