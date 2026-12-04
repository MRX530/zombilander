extends RefCounted
## Building-level control is distinct from regional chunk control. No new
## population: owners are existing faction IDs or the player refuge.
const Index = preload("res://scripts/open_world/perception/entity_index.gd")
const PLAYER: String = "player"
const CAPTURE_TIME: float = 12.0
const MAX_STRENGTH: int = 3
const CLAIM_COST := {"wood":2,"cloth":1}
const BARRICADE_COST := {"wood":2,"scrap":1}
var records: Dictionary = {}
var clock: float = 0.0
var index = Index.new()

func owner(site: String) -> String:
	return records.get(site,{}).get("owner","")

func strength(site: String) -> int:
	return int(records.get(site,{}).get("strength",0))

func create(faction: String) -> Dictionary:
	return {"owner":faction,"strength":0,"challenger":"","seconds":0.0}

func claim_player(site: String,inventory) -> bool:
	if site.is_empty() or not owner(site).is_empty(): return false
	if not inventory.transact(CLAIM_COST,{}): return false
	records[site] = create(PLAYER)
	return true

func reinforce(site: String,inventory,state) -> bool:
	if owner(site)!=PLAYER or strength(site)>0 or state.door(site)!="closed": return false
	if not inventory.transact(BARRICADE_COST,{}): return false
	records[site].strength = MAX_STRENGTH
	state.doors[site] = "barred"
	return true

func weaken(site: String) -> bool:
	if strength(site)<=0: return false
	records[site].strength -= 1
	return true

func remove_barricade(site: String) -> void:
	if records.has(site): records[site].strength = 0

func eligible_resident(actor: Dictionary,entrance: Vector2,site: String) -> bool:
	var faction: String = owner(site)
	if actor.get("sheltered_site","")==site and actor.get("hp",0.0)>0.0: return faction!=PLAYER and (faction=="" or actor.get("faction","")==faction)
	return faction!="" and faction!=PLAYER and actor.get("faction","")==faction and float(actor.get("hp",0.0))>0.0 and actor.home.distance_to(entrance)<=1.25 and actor.position.distance_to(entrance)<=2.4 and actor.task not in ["fight","flee","scavenge","trade"]

func fortify_npc(site: String,supplies,state) -> void:
	if state.door(site)!="closed" or strength(site)>0: return
	var stock: Dictionary = supplies.stores.get(site,{})
	for key in BARRICADE_COST:
		if int(stock.get(key,0))<int(BARRICADE_COST[key]): return
	for key in BARRICADE_COST: stock[key] -= BARRICADE_COST[key]
	records[site].strength = MAX_STRENGTH
	state.doors[site] = "barred"

func observe(site: String,presence: Dictionary,homes: Dictionary,dt: float,hostile: Callable) -> bool:
	# Return true only for a new claim or completed hostile capture.
	var current: String = owner(site)
	if current.is_empty():
		if presence.size()!=1 or homes.size()!=1: return false
		var faction: String = homes.keys()[0]
		if not presence.has(faction) or faction.is_empty() or faction==PLAYER: return false
		records[site] = create(faction)
		return true
	var record: Dictionary = records[site]
	# Player-owned refuges cannot be silently transferred by a background tick.
	if current==PLAYER: return false
	if presence.size()!=1 or presence.has(current):
		record.challenger = ""
		record.seconds = 0.0
		return false
	var challenger: String = presence.keys()[0]
	if challenger.is_empty() or challenger==PLAYER or not hostile.is_valid() or not bool(hostile.call(current,challenger)):
		record.challenger = ""
		record.seconds = 0.0
		return false
	if record.challenger!=challenger:
		record.challenger = challenger
		record.seconds = 0.0
	record.seconds += clampf(dt,0.0,2.0)
	if float(record.seconds)<CAPTURE_TIME: return false
	# Physical barricade is retained, not regenerated or duplicated on capture.
	record.owner = challenger
	record.challenger = ""
	record.seconds = 0.0
	return true

func step(humans,state,delta: float,visited_site: String = "",excluded: Dictionary = {}) -> void:
	clock += clampf(delta,0.0,0.25)
	if clock<2.0: return
	var dt: float = minf(clock,2.0)
	clock = 0.0
	index.rebuild(humans.active)
	for site in humans.supplies.active:
		# Player is directly interacting with this instance. Do not let a
		# coarse off-screen claim rewrite its doors or ownership mid-visit.
		if site==visited_site: continue
		var entrance: Vector2 = humans.supplies.active[site].position
		var presence: Dictionary = {}
		var homes: Dictionary = {}
		for id in index.query(entrance,2.4):
			if excluded.has(id) or not humans.active.has(id): continue
			var actor: Dictionary = humans.active[id]
			var faction: String = actor.get("faction","")
			if faction.is_empty() or float(actor.hp)<=0.0 or actor.task=="flee": continue
			presence[faction] = true
			if actor.home.distance_to(entrance)<=1.25: homes[faction] = true
		var claimed: bool = observe(site,presence,homes,dt,humans.factions.diplomacy.hostile)
		if claimed and presence.has(owner(site)) and homes.has(owner(site)):
			if not humans.shelter_enabled() or posmod(hash([site,humans.world_seed,14]),100)<22: fortify_npc(site,humans.supplies,state)

func snapshot() -> Dictionary:
	return records.duplicate(true)

func restore(data,stores: Dictionary,doors: Dictionary) -> bool:
	if not data is Dictionary or data.size()>stores.size(): return false
	for site in data:
		if not site is String or not stores.has(site): return false
		var record = data[site]
		if not record is Dictionary or record.size()!=4: return false
		var faction = record.get("owner")
		var challenger = record.get("challenger")
		var seconds = record.get("seconds")
		var hp = record.get("strength")
		if not faction is String or faction.is_empty() or not challenger is String or challenger==faction: return false
		if not (seconds is float or seconds is int) or not is_finite(float(seconds)) or seconds<0.0 or seconds>=CAPTURE_TIME: return false
		if (challenger.is_empty() and seconds!=0.0) or (faction==PLAYER and not challenger.is_empty()): return false
		if not hp is int or hp<0 or hp>MAX_STRENGTH: return false
		if hp>0 and doors.get(site,"closed")!="barred": return false
	records = data.duplicate(true)
	return true

func valid_factions(factions: Dictionary) -> bool:
	for record in records.values():
		if record.owner!=PLAYER and not factions.has(record.owner): return false
		if record.challenger!="" and not factions.has(record.challenger): return false
	return true
