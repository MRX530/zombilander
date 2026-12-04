extends RefCounted
## Regional factions with stable identity; local groups remain intact.
const LABELS: Array[String] = ["Comunidad","Guardia","Independientes"]
var seed_value: int
var factions: Dictionary = {}
var members: Dictionary = {}
func _init(seed_number: int = 1) -> void:
	seed_value = seed_number

func faction_for(home: Vector2) -> String:
	var region = Vector2i(floori(home.x/128.0),floori(home.y/128.0))
	var id: String = "faction:%d:%d" % [region.x,region.y]
	if not factions.has(id):
		var policy: int = posmod(hash([seed_value,region.x,region.y,0x638a]),3)
		factions[id] = {"id":id,"name":"%s %d,%d" % [LABELS[policy],region.x,region.y],"policy":policy,"region":region}
	return id

func register(actor: Dictionary) -> String:
	var id: String = actor.id
	if not members.has(id):
		members[id] = faction_for(actor.home)
	actor["faction"] = members[id]
	return members[id]

func remove(id: String) -> void:
	members.erase(id)

func count(faction: String) -> int:
	var total: int = 0
	for id in members:
		if members[id]==faction: total += 1
	return total
