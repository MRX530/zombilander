extends RefCounted
const Inventory = preload("res://scripts/open_world/survival/inventory.gd")
const Needs = preload("res://scripts/open_world/survival/player_needs.gd")
const Gathering = preload("res://scripts/open_world/survival/resource_gathering.gd")
const Crafting = preload("res://scripts/open_world/survival/crafting.gd")
const Refuge = preload("res://scripts/open_world/survival/refuge.gd")
const Supplies = preload("res://scripts/open_world/survivors/supply_sites.gd")
var inventory = Inventory.new()
var needs = Needs.new()
var gathering = Gathering.new()
var refuge = Refuge.new()
var feedback: String = ""
var feedback_time: float = 0.0

func announce(message: String) -> void:
	feedback = message
	feedback_time = 3.0

func act(action: String,position: Vector2,supplies: Supplies) -> bool:
	if needs.hp<=0.0: return false
	var site: String = gathering.nearby(supplies,position)
	var ok: bool = false
	match action:
		"food","water","bandage":
			ok = needs.use(inventory,action)
		"craft_bandage":
			ok = Crafting.craft(inventory,"bandage")
		"craft_bat":
			ok = Crafting.craft(inventory,"reinforced_bat")
		"upgrade":
			ok = refuge.upgrade(inventory,supplies,site,position)
		"loot":
			if site!="":
				for item in Gathering.ITEMS:
					if gathering.collect(inventory,supplies,position,site,item):
						announce("Recogido: "+item)
						return true
	announce("Acción realizada" if ok else "Sin recursos, fuera de alcance o acción innecesaria")
	return ok

func step(delta: float,position: Vector2,supplies: Supplies,moving: bool,sprinting: bool,rest_requested: bool,safe: bool) -> void:
	var bonus: float = refuge.rest_bonus(supplies,position)
	needs.step(delta,moving,sprinting,rest_requested and not moving and safe and bonus>0.0,maxf(1.0,bonus))
	feedback_time = maxf(0.0,feedback_time-delta)

func melee_damage() -> float:
	return 45.0 if inventory.count("reinforced_bat")>0 else 30.0

func snapshot() -> Dictionary:
	return {"version":1,"inventory":inventory.snapshot(),"needs":needs.snapshot(),"camps":refuge.snapshot()}
