extends Resource
## Gameplay and presentation parameters for a stable region ID.
var id: String
var label: String
var biome: String
var tint: Color
var danger: int
var buildings: float
var allowed: PackedStringArray
var zombies: int
var loot: int
var factions: bool
var settlement_priority: int

func _init(key: String = "",title: String = "",land: String = "",color: Color = Color.WHITE,risk: int = 1,density: float = 1.0,types: String = "",infected: int = 0,loot_level: int = 1,has_factions: bool = false,priority: int = 0) -> void:
	id = key
	label = title
	biome = land
	tint = color
	danger = risk
	buildings = density
	allowed = types.split(",")
	zombies = infected
	loot = loot_level
	factions = has_factions
	settlement_priority = priority
