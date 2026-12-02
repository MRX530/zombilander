extends RefCounted
const Diplomacy = preload("res://scripts/open_world/factions/diplomacy.gd")
const Territory = preload("res://scripts/open_world/factions/territory.gd")
const Grid = preload("res://scripts/open_world/core/chunk_coordinates.gd")
## Pressure accumulates only when real shortages meet rival claims.
static func pressure(a: Dictionary,b: Dictionary,territory: Territory) -> float:
	var af: String = a.get("faction","")
	var bf: String = b.get("faction","")
	if af=="" or bf=="" or af==bf or a.position.distance_to(b.position)>8.0: return 0.0
	var owner_a: String = territory.owners.get(Grid.cell_at(a.position),"")
	var owner_b: String = territory.owners.get(Grid.cell_at(b.position),"")
	var trespass: bool = owner_a==bf or owner_b==af
	var shortage: bool = (a.food==0 and a.hunger>=55.0) or (a.water==0 and a.thirst>=55.0) or (b.food==0 and b.hunger>=55.0) or (b.water==0 and b.thirst>=55.0)
	if trespass and shortage: return -8.0
	return 0.0

static func nearest_enemy(actor: Dictionary,actors: Dictionary,diplomacy: Diplomacy,candidates: Variant = null,visible: Callable = Callable()) -> Dictionary:
	var result: Dictionary = {}
	var best: float = 81.0
	for id in (actors.keys() if candidates==null else candidates):
		if id==actor.id: continue
		var other: Dictionary = actors[id]
		if not diplomacy.hostile(actor.get("faction",""),other.get("faction","")): continue
		var distance: float = actor.position.distance_squared_to(other.position)
		if distance<best and (not visible.is_valid() or bool(visible.call(other.position))):
			best = distance
			result = {"id":id,"position":other.position,"human":true}
	return result
