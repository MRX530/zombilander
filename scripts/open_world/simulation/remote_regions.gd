extends RefCounted
## Data-only evolution of previously loaded cells. No scene nodes or new populations.
const Tactics = preload("res://scripts/open_world/survivors/survivor_tactics.gd")
const Economy = preload("res://scripts/open_world/survivors/refuge_economy.gd")
const Mission = preload("res://scripts/open_world/survivors/supply_mission.gd")
const Policy = preload("res://scripts/open_world/survivors/population_policy.gd")
const Grid = preload("res://scripts/open_world/core/chunk_coordinates.gd")
const WorldModel = preload("res://scripts/open_world/chunk_world.gd")
const Humans = preload("res://scripts/open_world/survivors/survivor_population.gd")
const Needs = preload("res://scripts/open_world/survivors/needs.gd")
const Combat = preload("res://scripts/open_world/survivors/survivor_combat.gd")
const Barter = preload("res://scripts/open_world/factions/barter.gd")
const Conflict = preload("res://scripts/open_world/factions/conflict.gd")
const Diplomacy = preload("res://scripts/open_world/factions/diplomacy.gd")
const Journal = preload("res://scripts/open_world/simulation/event_journal.gd")
const DIRECTIONS: Array[Vector2i] = [Vector2i(1,0),Vector2i(-1,0),Vector2i(0,1),Vector2i(0,-1)]
const MAX_ELAPSED: float = 12.0
var cursor: int = 0
var processed: int = 0
var last_processed: int = 0
var last_scanned: int = 0
var last_backlog: float = 0.0
## Target a complete sweep every eight simulated seconds. A fractional credit
## amortizes work over physics calls rather than a burst at each clock tick.
const SWEEP_SECONDS: float = 8.0
const MAX_SCAN_RATE: float = 2048.0 # 128 x 128 maximum finite world / 8
var scan_credit: float = 0.0
var evolved_at: Dictionary = {}

func schedule(world: WorldModel,humans: Humans,now: int,delta: float,journal: Journal) -> void:
	if not is_finite(delta) or delta<=0.0: return
	var known_count: int = world.state.known_cells.size()
	if known_count==0:
		scan_credit = 0.0
		return
	var rate: float = minf(MAX_SCAN_RATE,maxf(4.0,float(known_count)/SWEEP_SECONDS))
	# A large delta is bounded like WorldClock; ordinary physics frames get
	# only their proportional share. No wall-clock deadline affects results.
	var bounded_delta: float = minf(delta,4.0)
	scan_credit = minf(float(known_count),scan_credit+bounded_delta*rate)
	var quota: int = mini(known_count,floori(scan_credit))
	if quota==0: return
	scan_credit -= float(quota)
	_scan(world,humans,now,journal,quota,quota,true)


func tick(world: WorldModel,humans: Humans,now: int,journal: Journal,budget: int = 4) -> void:
	_scan(world,humans,now,journal,maxi(0,budget)*4,budget,false)

func _scan(world: WorldModel,humans: Humans,now: int,journal: Journal,scan_budget: int,evolve_budget: int,proportional: bool) -> void:
	last_processed = 0
	last_scanned = 0
	last_backlog = 0.0
	var known: Array[Vector2i] = world.state.known_cells
	var limit: int = mini(known.size(),scan_budget)
	while last_scanned<limit and last_processed<evolve_budget:
		if cursor>=known.size(): cursor = 0
		var cell: Vector2i = known[cursor]
		cursor += 1
		last_scanned += 1
		if world.active.has(cell) or not world.changed.has(cell): continue
		var prior: float = float(world.state.remote_since.get(cell,float(now)-1.0))
		last_backlog = maxf(last_backlog,float(now)-prior)
		if world.changed[cell].is_empty() and humans.dormant.get(cell,{}).is_empty():
			world.state.remote_since[cell] = float(now)
			if proportional: humans.factions.territory.contests.erase(cell)
			continue
		var dt: float = clampf(float(now)-prior,0.0,MAX_ELAPSED)
		if dt<=0.0: continue
		# During catch-up a small world can wrap several times in one second.
		# Never move a sector clock twice while its actors reject duplicate ticks.
		if proportional:
			if int(evolved_at.get(cell,-1))==now: continue
			evolved_at[cell] = now
		world.state.remote_since[cell] = prior+dt
		evolve(world,humans,cell,now,dt,journal)
		last_processed += 1
		processed += 1

static func nearby_danger(actor: Dictionary,zombies: Dictionary) -> bool:
	for zombie in zombies.values():
		if not zombie.has("continuous_residency") and actor.position.distance_squared_to(zombie.position)<=81.0: return true
	return false

func stock_id(humans: Humans,cell: Vector2i,resource: String) -> String:
	for i in range(preload("res://scripts/open_world/generation/settlement_layout.gd").MAX_BUILDINGS):
		var key: String = "building:%d:%d:%d" % [cell.x,cell.y,i]
		if humans.supplies.stores.has(key) and int(humans.supplies.stores[key].get(resource,0))>0: return key
	return ""

func neighbor(world: WorldModel,humans: Humans,cell: Vector2i,id: String,now: int,resource: String = "") -> Vector2i:
	var first: int = posmod(hash([id,int(float(now)/8.0)]),4)
	for i in range(4):
		var candidate: Vector2i = cell+DIRECTIONS[(first+i)%4]
		if world.active.has(candidate) or not world.changed.has(candidate): continue
		if resource!="":
			if not humans.visited.has(candidate) or stock_id(humans,candidate,resource)=="": continue
			if humans.dormant.get(candidate,{}).size()>=12: continue
		elif world.changed[candidate].size()>=24: continue
		return candidate
	return cell

func relocate(p: Vector2,cell: Vector2i) -> Vector2:
	var origin: Vector2 = Vector2(cell)*Grid.CHUNK_SIZE
	return origin+Vector2(clampf(p.x-origin.x,2.0,30.0),clampf(p.y-origin.y,2.0,30.0))

func transfer(humans: Humans,world: WorldModel,people: Dictionary,actor: Dictionary,source: Vector2i,destination: Vector2i,now: int,journal: Journal) -> bool:
	if world.active.has(destination):
		if not humans.receive_migrant(actor,destination):
			actor.position = relocate(actor.position,source)
			return false
		actor["remote_at"] = float(now)
	else:
		if not humans.dormant.has(destination): humans.dormant[destination] = {}
		humans.dormant[destination][actor.id] = actor
	people.erase(actor.id)
	journal.record(now,"human_migration",source,{"id":actor.id,"to":destination})
	return true

## Data-only combat policy shares the local tactical decision. No geometry is
## fabricated remotely: movement is bounded to known sectors and a single
## adjacent crossing, with the normal transfer preserving identity.
func react_to_danger(world: WorldModel,humans: Humans,actor: Dictionary,cell: Vector2i,zombies: Dictionary,elapsed: float) -> Vector2i:
	var p: Vector2 = actor.position
	var threats: Array[Vector2] = []
	var nearest: Vector2 = Vector2.INF
	var distance: float = 81.0
	for z in zombies.values():
		if z.has("continuous_residency"): continue
		var d: float = p.distance_squared_to(z.position)
		if d>81.0: continue
		threats.append(z.position)
		if d<=distance:
			distance = d
			nearest = z.position
	if threats.is_empty(): return cell
	var available: Callable = func(at: Vector2) -> bool:
		var next: Vector2i = Grid.cell_at(at)
		if next==cell: return true
		if absi(next.x-cell.x)+absi(next.y-cell.y)!=1: return false
		if world.active.has(next): return humans.last_cells.has(next)
		return world.changed.has(next)
	var decision: Dictionary = Tactics.choose(actor,nearest,threats,0.0,Callable(),available)
	actor.task = decision.task
	actor.goal = decision.goal
	if decision.task=="fight":
		# Move into melee range; the existing encounter loop resolves damage.
		if p.distance_to(nearest)>Combat.REACH:
			actor.position = p.move_toward(nearest,minf(1.8*elapsed,maxf(0.0,p.distance_to(nearest)-Combat.REACH)))
	else:
		actor.position = p.move_toward(decision.goal,3.3*elapsed)
	if p.distance_squared_to(actor.position)>0.0001: actor.facing = p.direction_to(actor.position)
	return Grid.cell_at(actor.position)

func evolve(world: WorldModel,humans: Humans,cell: Vector2i,now: int,dt: float,journal: Journal) -> void:
	var people: Dictionary = humans.dormant.get(cell,{})
	var zombies: Dictionary = world.changed[cell]
	var processed_people: Dictionary = {}
	for id in people.keys():
		var a: Dictionary = people[id]
		if a.has("continuous_residency"):
			a["remote_at"] = float(now)
			continue
		if int(a.get("remote_tick",-1))==now: continue
		a["remote_tick"] = now
		var elapsed: float = minf(MAX_ELAPSED if humans.shelter_enabled() else dt,maxf(0.0,float(now)-float(a.get("remote_at",now-dt))))
		a["remote_at"] = float(a.get("remote_at",now-dt))+elapsed
		if elapsed<=0.0: continue
		processed_people[id] = true
		a.clock += elapsed
		a.cooldown = maxf(0.0,float(a.cooldown)-elapsed)
		var autonomous: bool = humans.shelter_enabled()
		Needs.advance(a,elapsed,autonomous)
		Needs.consume(a)
		if a.hp<=0.0:
			people.erase(id)
			humans.factions.remove(id)
			journal.record(now,"survivor_death",cell,{"id":id,"cause":"needs"})
			continue
		if Policy.indoors(a):
			var sheltered: String = a.sheltered_site
			Needs.rest(a,elapsed,autonomous)
			for item in ["food","water"]:
				if a[item]==0 and (not autonomous or float(a.hunger if item=="food" else a.thirst)>=55.0) and int(humans.supplies.stores.get(sheltered,{}).get(item,0))>0:
					humans.supplies.stores[sheltered][item] -= 1
					a[item] += 1
			Economy.exchange_at_home(a,sheltered,humans.supplies.stores)
			if not Policy.can_leave(a,fposmod(8.0+float(now)*24.0/1200.0,24.0)): continue
			a.erase("sheltered_site")
		var safe: bool = not nearby_danger(a,zombies) if autonomous else zombies.is_empty()
		if autonomous and not safe:
			var destination: Vector2i = react_to_danger(world,humans,a,cell,zombies,elapsed)
			if destination!=cell:
				if transfer(humans,world,people,a,cell,destination,now,journal): processed_people.erase(id)
			continue
		if a.fatigue>=65.0 and safe:
			a.task = "rest"
			Needs.rest(a,elapsed,autonomous)
		elif not autonomous:
			a.task = "scavenge"
		elif safe:
			# Tactical tasks refer to live local targets, not permanent jobs.
			# Once the threat has gone, allow normal shelter and supply decisions.
			a.task = "patrol"
		var resource: String = Needs.preferred_resource(a) if autonomous else ("water" if a.thirst>=a.hunger else "food")
		if autonomous:
			var hour: float = fposmod(8.0+float(now)*24.0/1200.0,24.0)
			var home_site: String = Economy.home_site(humans,a)
			var available: Dictionary = {}
			for presented in humans.last_cells: available[presented] = true
			Economy.exchange_at_home(a,home_site,humans.supplies.stores)
			var delivery: Dictionary = Economy.return_plan(humans,a)
			if not delivery.is_empty() and a.position.distance_to(a.home)>1.05 and safe and not Needs.urgent_supply(a):
				var dest: Vector2i = Mission.advance_remote(world,a,cell,{"goal":a.home},elapsed,available)
				a.task = "return_home"
				if dest!=cell:
					if transfer(humans,world,people,a,cell,dest,now,journal): processed_people.erase(id)
				continue
			if Grid.cell_at(a.home)==cell and Policy.wants_shelter(a,hour) and safe and not Needs.urgent_supply(a):
				if not home_site.is_empty():
					a.position = a.position.move_toward(a.home,elapsed*1.65)
					if a.position.distance_to(a.home)<1.05:
						a["sheltered_site"] = home_site
						a.task = "rest"
					continue
			var m: Dictionary = Mission.current(a,humans.supplies.stores)
			if not m.is_empty() and Needs.urgent_supply(a) and m.resource!=resource:
				a.erase("supply_mission")
				m = {}
			if m.is_empty() and not home_site.is_empty() and a[resource]>0:
				var communal: String = Economy.deficit(a,humans.supplies.stores[home_site])
				if not communal.is_empty(): resource = communal
			if m.is_empty() and (a[resource]==0 or (not home_site.is_empty() and Economy.deficit(a,humans.supplies.stores[home_site])==resource)) and safe:
				m = Mission.plan_remote(world,humans,a,cell,resource)
				if not m.is_empty(): journal.record(now,"supply_mission",cell,{"id":id,"site":m.site,"resource":resource})
			if not m.is_empty() and safe:
				var destination: Vector2i = Mission.advance_remote(world,a,cell,m,elapsed,available)
				if destination!=cell:
					if transfer(humans,world,people,a,cell,destination,now,journal): processed_people.erase(id)
				elif Mission.complete(a,humans.supplies.stores):
					journal.record(now,"supply_mission_completed",cell,{"id":id,"site":m.site,"resource":m.resource})
					if Economy.consider_relocation(humans,a,m.site,m.goal): journal.record(now,"refuge_relocated",cell,{"id":id,"site":m.site})
				continue
		if a[resource]==0 and not autonomous:
			var site: String = stock_id(humans,cell,resource)
			if site!="":
				humans.supplies.stores[site][resource] -= 1
				a[resource] += 1
			elif not autonomous:
				var target: Vector2i = neighbor(world,humans,cell,id,now,resource)
				if target!=cell and elapsed>=1.0:
					if not humans.dormant.has(target): humans.dormant[target] = {}
					a.position = relocate(a.position,target)
					humans.dormant[target][id] = a
					people.erase(id)
					processed_people.erase(id)
					journal.record(now,"human_migration",cell,{"id":id,"to":target})
	for id in zombies.keys():
		var z: Dictionary = zombies[id]
		if z.has("continuous_residency"):
			z["remote_at"] = float(now)
			continue
		if int(z.get("remote_tick",-1))==now: continue
		z["remote_tick"] = now
		var elapsed: float = minf(MAX_ELAPSED if humans.shelter_enabled() else dt,maxf(0.0,float(now)-float(z.get("remote_at",now-dt))))
		z["remote_at"] = float(z.get("remote_at",now-dt))+elapsed
		if elapsed<=0.0: continue
		z.memory = maxf(0.0,float(z.memory)-elapsed)
		z["windup"] = 0.0
		z["cooldown"] = 0.0
		if not people.is_empty():
			var victim: String = ""
			var distance: float = 81.0
			for human_id in people:
				if Policy.indoors(people[human_id]) or people[human_id].has("continuous_residency"): continue
				var d: float = z.position.distance_squared_to(people[human_id].position)
				if d<distance:
					distance = d
					victim = human_id
			if victim!="":
				var a: Dictionary = people[victim]
				var p: Vector2 = a.position
				if distance>4.0:
					z.position = z.position.move_toward(p,elapsed*1.4)
				else:
					a.hp = maxf(0.0,float(a.hp)-minf(elapsed,3.0)*3.0)
					if (a.task=="fight" if humans.shelter_enabled() else a.courage>=0.55): z["hp"] = maxf(0.0,float(z.get("hp",60.0))-minf(elapsed,3.0)*Combat.zombie_damage(a.skill)/(Combat.WINDUP+Combat.COOLDOWN))
					journal.record(now,"zombie_encounter",cell,{"human":victim,"zombie":id})
					if a.hp<=0.0:
						people.erase(victim)
						humans.factions.remove(victim)
						journal.record(now,"survivor_death",cell,{"id":victim,"cause":"zombie"})
					if float(z.get("hp",60.0))<=0.0:
						zombies.erase(id)
						journal.record(now,"zombie_death",cell,{"id":id})
						continue
				continue
		if posmod(hash([id,now]),8)==0:
			var target: Vector2i = neighbor(world,humans,cell,id,now)
			if target!=cell:
				z.position = relocate(z.position,target)
				z.target = z.position
				world.changed[target][id] = z
				zombies.erase(id)
				journal.record(now,"zombie_migration",cell,{"id":id,"to":target})
	# Pairwise interactions are limited to actual co-located individuals.
	var ids: Array = people.keys()
	var pressured: Dictionary = {}
	var hits: Dictionary = {}
	for i in range(ids.size()):
		var a: Dictionary = people[ids[i]]
		if not processed_people.has(ids[i]) or Policy.indoors(a): continue
		for j in range(i+1,ids.size()):
			var b: Dictionary = people[ids[j]]
			if not processed_people.has(ids[j]) or Policy.indoors(b): continue
			var af: String = a.get("faction","")
			var bf: String = b.get("faction","")
			var key: String = Diplomacy.pair(af,bf)
			if not humans.factions.diplomacy.hostile(af,bf) and Barter.exchange(a,b):
				humans.factions.trade_count += 1
				humans.factions.diplomacy.adjust(af,bf,5.0)
				journal.record(now,"trade",cell,{"a":a.id,"b":b.id})
			if not pressured.has(key) and Conflict.pressure(a,b,humans.factions.territory)<0.0:
				humans.factions.diplomacy.adjust(af,bf,-minf(dt,4.0)*2.0)
				pressured[key] = true
			if humans.factions.diplomacy.hostile(af,bf) and a.position.distance_to(b.position)<=3.0:
				if a.courage>=0.55: hits[b.id] = float(hits.get(b.id,0.0))+minf(dt,3.0)*4.0
				if b.courage>=0.55: hits[a.id] = float(hits.get(a.id,0.0))+minf(dt,3.0)*4.0
				journal.record(now,"faction_conflict",cell,{"a":a.id,"b":b.id})
	for id in hits:
		people[id].hp = maxf(0.0,float(people[id].hp)-float(hits[id]))
		humans.factions.conflict_hits += 1
		if people[id].hp<=0.0:
			people.erase(id)
			humans.factions.remove(id)
			journal.record(now,"survivor_death",cell,{"id":id,"cause":"faction"})
	var owner_before: String = humans.factions.territory.owners.get(cell,"")
	humans.factions.territory.update(people,dt,humans.factions.diplomacy.hostile,{cell:true})
	var owner_after: String = humans.factions.territory.owners.get(cell,"")
	if owner_before!=owner_after: journal.record(now,"territory_capture",cell,{"owner":owner_after})
	if people.is_empty(): humans.dormant.erase(cell)
