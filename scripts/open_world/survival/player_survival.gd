extends RefCounted
const Inventory = preload("res://scripts/open_world/survival/inventory.gd")
const Needs = preload("res://scripts/open_world/survival/player_needs.gd")
const Gathering = preload("res://scripts/open_world/survival/resource_gathering.gd")
const Crafting = preload("res://scripts/open_world/survival/crafting.gd")
const Refuge = preload("res://scripts/open_world/survival/refuge.gd")
const Supplies = preload("res://scripts/open_world/survivors/supply_sites.gd")
const Weapons = preload("res://scripts/open_world/survival/weapon_profiles.gd")
var equipped: String = "bat"
var inventory = Inventory.new()
var needs = Needs.new()
var gathering = Gathering.new()
const Nature = preload("res://scripts/open_world/survival/natural_resources.gd")
var nature = Nature.new()
var refuge = Refuge.new()
var feedback: String = ""
var feedback_time: float = 0.0
var rain_collected: Dictionary = {}
var weather: int = 0
var hour: float = 12.0

func announce(message: String) -> void:
	feedback = message
	feedback_time = 3.0

func act(action: String,position: Vector2,supplies: Supplies) -> bool:
	if needs.hp<=0.0: return false
	var site: String = gathering.nearby(supplies,position)
	var ok: bool = false
	match action:
		"food","water","bandage","antiseptic","cooked_meat","raw_meat","dirty_water":
			ok = needs.use(inventory,action)
		"craft_bandage":
			ok = Crafting.craft(inventory,"bandage")
		"craft_antiseptic":
			ok = Crafting.craft(inventory,"antiseptic")
		"make_charcoal":
			ok = refuge.rest_bonus(supplies,position)>0.0 and Crafting.craft(inventory,"charcoal")
		"cook_meat":
			ok = refuge.rest_bonus(supplies,position)>0.0 and inventory.transact({"raw_meat":1,"wood":1},{"cooked_meat":1})
		"purify_water":
			ok = refuge.rest_bonus(supplies,position)>0.0 and inventory.transact({"dirty_water":1,"charcoal":1},{"water":1})
		"collect_rain":
			if site!="" and refuge.camps.has(site) and weather>=2 and float(rain_collected.get(site,0.0))>=8.0:
				ok = inventory.add("dirty_water")
				if ok: rain_collected[site] = 0.0
		"craft_bat":
			ok = Crafting.craft(inventory,"reinforced_bat")
			if ok: equipped = "reinforced_bat"
		"craft_axe","craft_spear":
			var weapon: String = action.trim_prefix("craft_")
			ok = Crafting.craft(inventory,weapon)
			if ok: equipped = weapon
		"equip_bat","equip_axe","equip_spear":
			var weapon: String = action.trim_prefix("equip_")
			if weapon=="bat":
				equipped = "reinforced_bat" if inventory.count("reinforced_bat")>0 else "bat"
				ok = true
			elif inventory.count(weapon)>0:
				equipped = weapon
				ok = true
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

func step(delta: float,position: Vector2,supplies: Supplies,moving: bool,sprinting: bool,rest_requested: bool,safe: bool,weather_value: int = 0,hour_value: float = 12.0) -> void:
	var bonus: float = refuge.rest_bonus(supplies,position)
	weather = weather_value
	hour = hour_value
	needs.step(delta,moving,sprinting,rest_requested and not moving and safe and bonus>0.0,maxf(1.0,bonus),weather,hour,bonus>=2.0)
	if weather>=2 and bonus>0.0:
		var site: String = gathering.nearby(supplies,position)
		if refuge.camps.has(site): rain_collected[site] = minf(8.0,float(rain_collected.get(site,0.0))+delta)
	feedback_time = maxf(0.0,feedback_time-delta)

func movement_factor() -> float:
	var burden: float = inventory.weight()/maxf(0.1,inventory.capacity)
	return needs.movement_factor()*lerpf(1.0,0.72,smoothstep(0.65,1.0,burden))

func weapon_profile() -> Dictionary:
	return Weapons.get_profile(equipped)

func melee_damage() -> float:
	return float(weapon_profile().damage)

func snapshot() -> Dictionary:
	return {"version":1,"inventory":inventory.snapshot(),"needs":needs.snapshot(),"camps":refuge.snapshot(),"equipped":equipped,"rain_collected":rain_collected.duplicate(),"nature":nature.snapshot()}
