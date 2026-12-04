extends RefCounted
## Balance values in seconds, meters and HP. Shared existing rigged weapon assets.
const DATA: Dictionary = {
	"bat":{"label":"Bate","kind":0,"style":0,"damage":30.0,"reach":2.0,"windup":0.30,"recovery":0.38},
	"reinforced_bat":{"label":"Bate reforzado","kind":0,"style":0,"damage":45.0,"reach":2.0,"windup":0.30,"recovery":0.38},
	"axe":{"label":"Hacha","kind":1,"style":1,"damage":62.0,"reach":1.85,"windup":0.42,"recovery":0.50},
	"spear":{"label":"Lanza","kind":3,"style":3,"damage":34.0,"reach":2.65,"windup":0.34,"recovery":0.40}
}
static func get_profile(id: String) -> Dictionary:
	return DATA.get(id,DATA["bat"])
