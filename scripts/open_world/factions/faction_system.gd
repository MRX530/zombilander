extends RefCounted
const Membership = preload("res://scripts/open_world/factions/membership.gd")
const Diplomacy = preload("res://scripts/open_world/factions/diplomacy.gd")
const Territory = preload("res://scripts/open_world/factions/territory.gd")
const Barter = preload("res://scripts/open_world/factions/barter.gd")
const Conflict = preload("res://scripts/open_world/factions/conflict.gd")
const Grid = preload("res://scripts/open_world/core/chunk_coordinates.gd")
var membership: Membership
var diplomacy = Diplomacy.new()
var territory = Territory.new()
var trade_count: int = 0
var conflict_hits: int = 0
var clock: float = 0.0

func _init(seed_value: int = 1) -> void:
	membership = Membership.new(seed_value)

func register(actor: Dictionary) -> void:
	var faction: String = membership.register(actor)
	territory.claim(Grid.cell_at(actor.home),faction)

func remove(id: String) -> void:
	membership.remove(id)

func nearest_enemy(actor: Dictionary,actors: Dictionary,candidates: Variant = null,visible: Callable = Callable()) -> Dictionary:
	return Conflict.nearest_enemy(actor,actors,diplomacy,candidates,visible)

func trade_goal(actor: Dictionary,actors: Dictionary,candidates: Variant = null) -> Dictionary:
	var best: float = 100.0
	var result: Dictionary = {}
	for id in (actors.keys() if candidates==null else candidates):
		if id==actor.id: continue
		var other: Dictionary = actors[id]
		if diplomacy.hostile(actor.get("faction",""),other.get("faction","")): continue
		if not Barter.complementary(actor,other): continue
		var distance: float = actor.position.distance_squared_to(other.position)
		if distance<best:
			best = distance
			result = {"task":"trade","goal":other.position,"partner":id}
	return result

func exchange_now(a: Dictionary,b: Dictionary) -> bool:
	if diplomacy.hostile(a.get("faction",""),b.get("faction","")) or not Barter.exchange(a,b): return false
	trade_count += 1
	diplomacy.adjust(a.get("faction",""),b.get("faction",""),5.0)
	return true

func step(actors: Dictionary,dt: float,scope: Dictionary = {},index: Variant = null) -> void:
	territory.update(actors,dt,diplomacy.hostile,scope)
	clock += dt
	if clock<4.0: return
	clock = 0.0
	var ids: Array = actors.keys()
	var pressured: Dictionary = {}
	var ranks: Dictionary = {}
	for i in range(ids.size()): ranks[ids[i]] = i
	for i in range(ids.size()):
		var a: Dictionary = actors[ids[i]]
		var candidates: Array = ids.slice(i+1) if index==null else index.query(a.position,8.0)
		for other_id in candidates:
			if int(ranks.get(other_id,-1))<=i: continue
			var b: Dictionary = actors[other_id]
			var af: String = a.get("faction","")
			var bf: String = b.get("faction","")
			if af=="" or bf=="": continue
			if not diplomacy.hostile(af,bf) and Barter.exchange(a,b):
				trade_count += 1
				diplomacy.adjust(af,bf,5.0)
			var pressure: float = Conflict.pressure(a,b,territory)
			var key: String = Diplomacy.pair(af,bf)
			if pressure<0.0 and not pressured.has(key):
				diplomacy.adjust(af,bf,pressure)
				pressured[key] = true

func snapshot() -> Dictionary:
	return {"version":1,"factions":membership.factions.duplicate(true),"members":membership.members.duplicate(true),"relations":diplomacy.relations.duplicate(true),"owners":territory.owners.duplicate(true),"contests":territory.contests.duplicate(true),"trades":trade_count,"conflict_hits":conflict_hits,"clock":clock}
