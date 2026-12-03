extends RefCounted
## Shared stock is the actual building inventory, not a second resource pool.
const Supplies = preload("res://scripts/open_world/survivors/supply_sites.gd")
const Grid = preload("res://scripts/open_world/core/chunk_coordinates.gd")
const Mission = preload("res://scripts/open_world/survivors/supply_mission.gd")
const RESERVE_LIMIT: int = 6
const GOODS: Array[String] = ["food","water"]

static func home_site(humans,actor: Dictionary) -> String:
	var saved: String = actor.get("home_site","")
	if not saved.is_empty() and humans.supplies.stores.has(saved): return saved
	var cell: Vector2i = Grid.cell_at(actor.home)
	if humans.supplies.active.size()>0:
		var nearby: String = humans.supplies.entry_nearby(actor.home,2.6)
		if not nearby.is_empty() and actor.home.distance_to(humans.supplies.active[nearby].position)<=1.4:
			actor["home_site"] = nearby
			return nearby
	for building in humans.roster.catalog.layout.describe(cell):
		if building.kind=="church" or not humans.supplies.stores.has(building.id): continue
		if actor.home.distance_to(Supplies.entrance(building))<=1.4:
			actor["home_site"] = building.id
			return building.id
	return ""

static func exchange_at_home(actor: Dictionary,site: String,stocks: Dictionary) -> Dictionary:
	var delta: Dictionary = {}
	if not stocks.has(site) or actor.position.distance_to(actor.home)>1.05: return delta
	var stock: Dictionary = stocks[site]
	for resource in GOODS:
		var need: float = float(actor.hunger if resource=="food" else actor.thirst)
		var n: int = int(stock.get(resource,0))
		if actor[resource]==0 and need>=45.0 and n>0:
			stock[resource] = n-1
			actor[resource] += 1
			delta[resource] = -1
		elif actor[resource]>=2 and n<RESERVE_LIMIT:
			stock[resource] = n+1
			actor[resource] -= 1
			delta[resource] = 1
	return delta

static func deficit(actor: Dictionary,stock: Dictionary) -> String:
	# Keep a personal reserve first; communal collection is voluntary and
	# yields to hunger, exhaustion and combat.
	if actor.hp<45.0 or actor.fatigue>=75.0: return ""
	if actor.hunger>=65.0 and actor.food==0: return "food"
	if actor.thirst>=65.0 and actor.water==0: return "water"
	if actor.role not in ["worker","scavenger"] and float(actor.generosity)<0.55: return ""
	if actor.food==0 or actor.water==0: return ""
	var food: int = int(stock.get("food",0))
	var water: int = int(stock.get("water",0))
	var resource: String = "water" if water<=food else "food"
	if int(stock.get(resource,0))>=2 or actor[resource]>=2: return ""
	return resource

static func return_plan(humans,actor: Dictionary) -> Dictionary:
	var site: String = home_site(humans,actor)
	if site.is_empty(): return {}
	var stock: Dictionary = humans.supplies.stores[site]
	for resource in GOODS:
		if actor[resource]>=2 and int(stock.get(resource,0))<RESERVE_LIMIT:
			return {"task":"return_home","goal":actor.home,"site":site}
	return {}

static func local_supply(humans,actor: Dictionary) -> Dictionary:
	var site: String = home_site(humans,actor)
	if site.is_empty(): return {}
	var resource: String = deficit(actor,humans.supplies.stores[site])
	if resource.is_empty(): return {}
	var source: String = humans.supplies.nearest(actor.position,resource,site)
	if source.is_empty(): return {}
	var dest: Vector2 = humans.supplies.active[source].position
	if dest.distance_to(actor.position)>64.0: return {}
	return {"task":"scavenge","goal":dest,"site":source,"resource":resource}

static func valid_home(actor: Dictionary,stocks: Dictionary) -> bool:
	if not actor.has("home_site"): return true
	var site = actor.home_site
	if not site is String or not stocks.has(site): return false
	var parts: PackedStringArray = site.split(":")
	if parts.size()!=4 or parts[0]!="building" or not parts[1].is_valid_int() or not parts[2].is_valid_int(): return false
	return Grid.cell_at(actor.home).distance_squared_to(Vector2i(parts[1].to_int(),parts[2].to_int()))<=2

## Permanent relocation only to a real supplied, non-hostile building
## already reached by this person. Preserve faction, identity and inventory.
static func consider_relocation(humans,actor: Dictionary,site: String,goal: Vector2) -> bool:
	var old: String = home_site(humans,actor)
	if old.is_empty() or old==site or not humans.supplies.stores.has(site) or actor.position.distance_to(goal)>1.05: return false
	var former: Dictionary = humans.supplies.stores[old]
	var target: Dictionary = humans.supplies.stores[site]
	if int(former.get("food",0))+int(former.get("water",0))>1 or int(target.get("food",0))+int(target.get("water",0))<5: return false
	if goal.distance_to(actor.home)<16.0: return false
	var owner: String = humans.factions.territory.owners.get(Grid.cell_at(goal),"")
	if not owner.is_empty() and humans.factions.diplomacy.hostile(actor.faction,owner): return false
	actor["home_site"] = site
	actor["relocated"] = true
	actor.home = goal
	actor.goal = goal
	actor.erase("sheltered_site")
	humans.resident_assignments.erase(actor.id)
	return true
