extends RefCounted
## Validates into new model instances; live session is untouched on failure.
const WorldModel = preload("res://scripts/open_world/chunk_world.gd")
const Humans = preload("res://scripts/open_world/survivors/survivor_population.gd")
const GlobalSim = preload("res://scripts/open_world/simulation/global_simulation.gd")
const Survival = preload("res://scripts/open_world/survival/player_survival.gd")
const Inventory = preload("res://scripts/open_world/survival/inventory.gd")
const Grid = preload("res://scripts/open_world/core/chunk_coordinates.gd")
const Economy = preload("res://scripts/open_world/survivors/refuge_economy.gd")
const Mission = preload("res://scripts/open_world/survivors/supply_mission.gd")
const Residency = preload("res://scripts/open_world/survival/continuous_residency.gd")
const MAX_CELLS: int = 100000
const VERSION: int = 1

static func number(value,low: float,high: float) -> bool:
	return (value is float or value is int) and is_finite(float(value)) and float(value)>=low and float(value)<=high

static func nonnegative_int(value) -> bool:
	return value is int and value>=0

static func vector(value) -> bool:
	return value is Vector2 and value.is_finite() and absf(value.x)<100000000.0 and absf(value.y)<100000000.0

static func capture(world: WorldModel,humans: Humans,simulation: GlobalSim,survival: Survival,position: Vector2) -> Dictionary:
	var state: Dictionary = world.snapshot()
	for cell in world.active:
		for actor in state.populations[cell].values():
			actor["remote_at"] = float(simulation.clock.seconds)
	state["known"] = world.state.known_cells.duplicate()
	state["remote_since"] = world.state.remote_since.duplicate()
	return {"version":VERSION,"seed":world.world_seed,"position":position,"world":state,"humans":humans.snapshot(),"simulation":simulation.snapshot(),"survival":survival.snapshot()}

static func validate(payload: Dictionary) -> bool:
	return not stage(payload,1).is_empty()

# All continue/recovery entry points must select a living player. A dead
# primary must not mask a valid living backup.
static func validate_living(payload: Dictionary) -> bool:
	return validate(payload) and float(payload.survival.needs.hp)>0.0

static func valid_actor(id,actor,cell: Vector2i) -> bool:
	if not id is String or not actor is Dictionary or actor.get("id")!=id: return false
	for key in ["position","home","goal","facing"]:
		if not vector(actor.get(key)): return false
	if Grid.cell_at(actor.position)!=cell: return false
	for key in ["hunger","thirst","fatigue","hp"]:
		if not number(actor.get(key),0.0,100.0): return false
	if actor.hp<=0.0: return false
	for key in ["courage","generosity","skill"]:
		if not number(actor.get(key),0.0,1.0): return false
	for key in ["food","water"]:
		if not nonnegative_int(actor.get(key)): return false
	for key in ["clock","cooldown"]:
		if not number(actor.get(key),0.0,1.0e12): return false
	for key in ["group","role","task","faction"]:
		if not actor.get(key) is String: return false
	for key in ["remote_at","remote_tick"]:
		if actor.has(key) and not number(actor[key],0.0,1.0e12): return false
	if actor.has("detour") and not vector(actor.detour): return false
	if actor.has("relocated") and (not actor.relocated is bool or not actor.has("home_site")): return false
	if actor.has("sheltered_site") and (not actor.sheltered_site is String or not actor.sheltered_site.begins_with("building:")): return false
	return true

static func stage(payload: Dictionary,radius: int = 2) -> Dictionary:
	if payload.get("version")!=VERSION or not payload.get("seed") is int or not vector(payload.get("position")): return {}
	for key in ["world","humans","simulation","survival"]:
		if not payload.get(key) is Dictionary: return {}
	var w: Dictionary = payload.world
	var h: Dictionary = payload.humans
	var s: Dictionary = payload.simulation
	var p: Dictionary = payload.survival
	if w.get("seed")!=payload.seed or h.get("seed")!=payload.seed or h.get("version")!=1 or s.get("version")!=1 or p.get("version")!=1: return {}
	if not nonnegative_int(s.get("seconds")) or not nonnegative_int(s.get("cursor")) or not number(s.get("debt"),0.0,1.0e12): return {}
	if not nonnegative_int(s.get("seed_cursor",GlobalSim.due_seeds(s.seconds))) or int(s.get("seed_cursor",GlobalSim.due_seeds(s.seconds)))>GlobalSim.due_seeds(s.seconds): return {}
	if not s.get("events") is Array or s.events.size()>64 or not nonnegative_int(s.get("event_total")): return {}
	for event in s.events:
		if not event is Dictionary or not event.get("kind") is String or not event.get("cell") is Vector2i or not nonnegative_int(event.get("tick")) or not nonnegative_int(event.get("sequence")) or not event.get("details") is Dictionary: return {}
		if event.tick>s.seconds or event.sequence>s.event_total: return {}
	if not w.get("populations") is Dictionary or w.populations.size()>MAX_CELLS: return {}
	var world = WorldModel.new(payload.seed,radius)
	world.state.simulation_time = float(s.seconds)
	if not world.restore(w): return {}
	if not world.permits(Grid.cell_at(payload.position)): return {}
	var sleeping: Dictionary = {}
	var zombie_ids: Dictionary = {}
	for cell in w.populations:
		for id in w.populations[cell]:
			if zombie_ids.has(id): return {}
			zombie_ids[id] = true
			var actor: Dictionary = w.populations[cell][id]
			if actor.has(Residency.KEY):
				var record = actor[Residency.KEY]
				if not Residency.valid(record,payload.seed) or record.human or record.cell!=cell: return {}
				sleeping[id] = record.duplicate(true)
			for key in ["facing","wander","detour"]:
				if actor.has(key) and not vector(actor[key]): return {}
			for key in ["windup","cooldown","remote_at","remote_tick","wander_index"]:
				if actor.has(key) and not number(actor[key],0.0,1.0e12): return {}
			if actor.has("attack_target") and not actor.attack_target is String: return {}
			# Reset pending attacks on session restart, retaining health and memory.
			world.changed[cell][id]["windup"] = 0.0
			world.changed[cell][id]["cooldown"] = 0.0
			if not world.changed[cell][id].has("remote_at"): world.changed[cell][id]["remote_at"] = float(s.seconds)
	if not w.get("known") is Array or w.known.size()!=w.populations.size() or not w.get("remote_since") is Dictionary: return {}
	var known: Dictionary = {}
	for cell in w.known:
		if not cell is Vector2i or known.has(cell) or not w.populations.has(cell): return {}
		known[cell] = true
	for cell in w.remote_since:
		if not known.has(cell) or not number(w.remote_since[cell],0.0,float(s.seconds)): return {}
	world.state.known_cells.assign(w.known)
	world.state.known = known
	for cell in w.remote_since: world.state.remote_since[cell] = w.remote_since[cell]
	var humans = Humans.new(payload.seed,world.profile)
	for key in ["active","dormant","visited","stores","factions"]:
		if not h.get(key) is Dictionary: return {}
	for cell in h.visited:
		if not cell is Vector2i or not known.has(cell) or h.visited[cell]!=true: return {}
	humans.visited = h.visited.duplicate(true)
	for id in h.stores:
		if not id is String or not h.stores[id] is Dictionary: return {}
		for key in ["food","water","wood","scrap","cloth","herbs","antiseptic","dirty_water","seeds","fuel"]:
			if not nonnegative_int(h.stores[id].get(key,0)): return {}
	humans.supplies.stores = h.stores.duplicate(true)
	var seen: Dictionary = {}
	for cell in h.dormant:
		if not known.has(cell) or not h.dormant[cell] is Dictionary: return {}
		for id in h.dormant[cell]:
			if seen.has(id) or not valid_actor(id,h.dormant[cell][id],cell): return {}
			if not Economy.valid_home(h.dormant[cell][id],h.stores): return {}
			if h.dormant[cell][id].has("supply_mission") and not Mission.valid_record(h.dormant[cell][id].supply_mission,h.stores): return {}
			if h.dormant[cell][id].has(Residency.KEY):
				var record = h.dormant[cell][id][Residency.KEY]
				if not Residency.valid(record,payload.seed) or not record.human or record.cell!=cell or sleeping.has(id): return {}
				sleeping[id] = record.duplicate(true)
			seen[id] = h.dormant[cell][id].faction
		humans.dormant[cell] = h.dormant[cell].duplicate(true)
	for id in h.active:
		var actor = h.active[id]
		if not actor is Dictionary or not vector(actor.get("position")): return {}
		var cell: Vector2i = Grid.cell_at(actor.position)
		if seen.has(id) or not known.has(cell) or not valid_actor(id,actor,cell): return {}
		if not Economy.valid_home(actor,h.stores): return {}
		if actor.has("supply_mission") and not Mission.valid_record(actor.supply_mission,h.stores): return {}
		if actor.has(Residency.KEY):
			var record = actor[Residency.KEY]
			if not Residency.valid(record,payload.seed) or not record.human or record.cell!=cell or sleeping.has(id): return {}
			sleeping[id] = record.duplicate(true)
		seen[id] = actor.faction
		if not humans.dormant.has(cell): humans.dormant[cell] = {}
		var copy: Dictionary = actor.duplicate(true)
		copy["remote_at"] = float(s.seconds)
		humans.dormant[cell][id] = copy
	var factions: Dictionary = h.factions
	if factions.get("version")!=1: return {}
	for key in ["factions","members","relations","owners","contests"]:
		if not factions.get(key) is Dictionary: return {}
	for id in factions.factions:
		var record = factions.factions[id]
		if not id is String or not record is Dictionary or record.get("id")!=id or not record.get("name") is String or not record.get("region") is Vector2i or not nonnegative_int(record.get("policy")): return {}
	if factions.members!=seen: return {}
	for id in seen:
		if not factions.factions.has(seen[id]): return {}
	for key in factions.relations:
		if not key is String or not number(factions.relations[key],-100.0,100.0): return {}
	for cell in factions.owners:
		if not cell is Vector2i or not factions.factions.has(factions.owners[cell]): return {}
	for cell in factions.contests:
		var contest = factions.contests[cell]
		if not factions.owners.has(cell) or not contest is Dictionary or not factions.factions.has(contest.get("faction")) or not number(contest.get("seconds"),0.0,15.0): return {}
	if not nonnegative_int(factions.get("trades")) or not nonnegative_int(factions.get("conflict_hits")) or not number(factions.get("clock"),0.0,4.0): return {}
	humans.factions.membership.factions = factions.factions.duplicate(true)
	humans.factions.membership.members = factions.members.duplicate(true)
	humans.factions.diplomacy.relations = factions.relations.duplicate(true)
	humans.factions.territory.owners = factions.owners.duplicate(true)
	humans.factions.territory.contests = factions.contests.duplicate(true)
	humans.factions.trade_count = factions.trades
	humans.factions.conflict_hits = factions.conflict_hits
	humans.factions.clock = factions.clock
	var simulation = GlobalSim.new()
	simulation.clock.seconds = s.seconds
	simulation.clock.debt = s.debt
	simulation.remote.cursor = s.cursor
	simulation.seed_cursor = int(s.get("seed_cursor",GlobalSim.due_seeds(s.seconds)))
	simulation.journal.events.assign(s.events.duplicate(true))
	simulation.journal.total = s.event_total
	if not simulation.expeditions.restore(s.get("expeditions",{}),world,humans.supplies): return {}
	if not simulation.incidents.restore(s.get("incidents",{}),world,humans.supplies,s.seconds): return {}
	var survival = Survival.new()
	if not survival.interiors.restore(p.get("interiors",{}),h.stores): return {}
	if not survival.interiors.occupation.valid_factions(factions.factions): return {}
	for key in ["inventory","needs","camps"]:
		if not p.get(key) is Dictionary: return {}
	var inventory: Dictionary = p.inventory
	if not number(inventory.get("capacity"),0.1,1000.0) or not inventory.get("items") is Dictionary: return {}
	for item in inventory.items:
		if not Inventory.WEIGHTS.has(item) or not nonnegative_int(inventory.items[item]): return {}
	for weapon in ["reinforced_bat","axe","spear"]:
		if int(inventory.items.get(weapon,0))>1: return {}
	if survival.inventory.weight_of(inventory.items)>float(inventory.capacity)+0.0001: return {}
	survival.inventory.capacity = inventory.capacity
	survival.inventory.items = inventory.items.duplicate()
	var equipped = p.get("equipped","reinforced_bat" if survival.inventory.count("reinforced_bat")>0 else "bat")
	if not equipped is String or equipped not in ["bat","reinforced_bat","axe","spear"]: return {}
	if equipped!="bat" and survival.inventory.count(equipped)<=0: return {}
	survival.equipped = equipped
	for key in ["hp","hunger","thirst","fatigue","stamina"]:
		if not number(p.needs.get(key),0.0,100.0): return {}
		survival.needs.set(key,p.needs[key])
	for key in ["bleeding","infection","wetness","sickness","pain","trauma"]:
		if not number(p.needs.get(key,0.0),0.0,100.0): return {}
		survival.needs.set(key,p.needs.get(key,0.0))
	if not number(p.needs.get("temperature",36.8),30.0,42.0): return {}
	survival.needs.temperature = p.needs.get("temperature",36.8)
	for id in p.camps:
		if not h.stores.has(id) or not p.camps[id] is int or p.camps[id]<1 or p.camps[id]>2: return {}
	survival.refuge.camps = p.camps.duplicate()
	var rain = p.get("rain_collected",{})
	if not rain is Dictionary or rain.size()>p.camps.size(): return {}
	for id in rain:
		if not p.camps.has(id) or not number(rain[id],0.0,8.0): return {}
	survival.rain_collected = rain.duplicate()
	var natural = p.get("nature",{"depleted":{},"carcasses":{}})
	if not natural is Dictionary or not natural.get("depleted") is Dictionary or not natural.get("carcasses") is Dictionary: return {}
	if natural.depleted.size()>MAX_CELLS or natural.carcasses.size()>MAX_CELLS: return {}
	for id in natural.depleted:
		if not id is String or not (id.begins_with("tree:") or id.begins_with("herb:")): return {}
		if not natural.depleted[id] is int or natural.depleted[id]<1 or natural.depleted[id]>(2 if id.begins_with("tree:") else 1): return {}
	var corpse_ids: Dictionary = {}
	for cell in natural.carcasses:
		if not cell is Vector2i or not natural.carcasses[cell] is Dictionary or natural.carcasses[cell].size()>12: return {}
		for id in natural.carcasses[cell]:
			var corpse = natural.carcasses[cell][id]
			if not id is String or not id.begins_with("animal:") or corpse_ids.has(id) or not corpse is Dictionary: return {}
			if not vector(corpse.get("position")) or Grid.cell_at(corpse.position)!=cell: return {}
			if not corpse.get("remaining") is int or corpse.remaining<1 or corpse.remaining>3: return {}
			corpse_ids[id] = true
	survival.nature.depleted = natural.depleted.duplicate()
	survival.nature.carcasses = natural.carcasses.duplicate(true)
	if not survival.campsystems.restore(p.get("camp_systems",{}),survival.refuge.camps,survival.inventory): return {}
	if not number(p.get("survival_time",0.0),0.0,1.0e12): return {}
	survival.survival_time = p.get("survival_time",0.0)
	for key in ["skills","durability"]:
		var values = p.get(key,{})
		if not values is Dictionary: return {}
		var target: Dictionary = survival.get(key)
		for id in values:
			if not target.has(id) or not number(values[id],0.0,1000.0 if key=="skills" else 100.0): return {}
			if key=="skills" and not values[id] is int: return {}
			target[id] = values[id]
	var profession = p.get("profession","none")
	if profession not in ["none","medic","builder","hunter"]: return {}
	survival.profession = profession
	var transport = p.get("transport",survival.transport.snapshot())
	if not transport is Dictionary or not transport.get("owned") is bool or not vector(transport.get("parked")): return {}
	if transport.owned and not world.permits(Grid.cell_at(transport.parked)): return {}
	if not number(transport.get("yaw"),-TAU,TAU) or not number(transport.get("fuel"),0.0,100.0) or not number(transport.get("condition"),0.0,100.0): return {}
	for key in ["owned","parked","yaw","fuel","condition"]: survival.transport.set(key,transport[key])
	var animal_deaths = payload.get("wildlife_dead",{})
	if not animal_deaths is Dictionary or animal_deaths.size()>100000: return {}
	for id in animal_deaths:
		if not id is String or not id.begins_with("animal:") or animal_deaths[id]!=true: return {}
	for id in corpse_ids:
		if not animal_deaths.has(id): return {}
	if not Residency.valid_roster(sleeping): return {}
	return {"continuous_residency":sleeping,"world":world,"humans":humans,"simulation":simulation,"survival":survival,"position":payload.position,"wildlife_dead":animal_deaths.duplicate()}
