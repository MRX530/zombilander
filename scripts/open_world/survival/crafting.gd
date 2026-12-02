extends RefCounted
const Inventory = preload("res://scripts/open_world/survival/inventory.gd")
const RECIPES: Dictionary = {
	"bandage":{"cloth":2},
	"reinforced_bat":{"wood":2,"scrap":2,"cloth":1}
}

static func craft(inventory: Inventory,recipe: String) -> bool:
	if not RECIPES.has(recipe): return false
	if recipe=="reinforced_bat" and inventory.count(recipe)>0: return false
	return inventory.transact(RECIPES[recipe],{recipe:1})
