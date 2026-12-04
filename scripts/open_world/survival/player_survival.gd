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
const CampSystems = preload("res://scripts/open_world/survival/camp_systems.gd")
var campsystems = CampSystems.new()
var survival_time: float = 0.0
var skills: Dictionary = {"gathering":0,"crafting":0,"combat":0,"medicine":0,"farming":0}
var profession: String = "none"
const Transport = preload("res://scripts/open_world/survival/transport.gd")
var transport = Transport.new()
var durability: Dictionary = {"bat":100.0,"reinforced_bat":100.0,"axe":100.0,"spear":100.0}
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
	if action.begins_with("loot_"):
		var item: String = action.trim_prefix("loot_")
		ok = site!="" and gathering.collect(inventory,supplies,position,site,item)
		if ok: gain("gathering",1)
		announce("Recurso recogido" if ok else "Agotado, mochila llena o fuera de alcance")
		return ok
	if action.begins_with("build_") or action.begins_with("store_") or action.begins_with("take_") or action in ["plant","water_crop","harvest","feed_chickens","collect_eggs","fuel_generator"]:
		ok = refuge.camps.has(site) and campsystems.act(site,action,inventory,survival_time)
		if ok:
			if action.begins_with("build_"): gain("crafting",3)
			elif action in ["plant","harvest","collect_eggs"]: gain("farming",2)
		announce("Acción realizada" if ok else "Requiere refugio, módulo, recursos o tiempo de producción")
		return ok
	match action:
		"profession_medic","profession_builder","profession_hunter":
			if profession=="none":
				profession = action.trim_prefix("profession_")
				var skill: String = {"medic":"medicine","builder":"crafting","hunter":"combat"}[profession]
				gain(skill,200)
				ok = true
		"craft_splint":
			ok = inventory.transact({"wood":1,"cloth":1},{"splint":1})
		"splint":
			ok = needs.use(inventory,"splint")
		"repair_weapon":
			if campsystems.built(site,"workbench") and durability[equipped]<100.0:
				ok = inventory.transact({"wood":1,"scrap":1},{})
				if ok: durability[equipped] = 100.0
		"clinic_treatment":
			if campsystems.built(site,"clinic") and campsystems.powered(site,survival_time) and (needs.infection>0.0 or needs.sickness>0.0):
				ok = inventory.remove("antiseptic")
				if ok:
					needs.infection = maxf(0.0,needs.infection-60.0)
					needs.sickness = maxf(0.0,needs.sickness-50.0)
					needs.trauma = maxf(0.0,needs.trauma-40.0)
					needs.pain = maxf(0.0,needs.pain-40.0)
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
						gain("gathering",1)
						announce("Recogido: "+item)
						return true
	if ok:
		if action in ["bandage","antiseptic","splint"]:
			needs.pain = maxf(0.0,needs.pain-2.0*level("medicine"))
		if action.begins_with("craft_"): gain("crafting",2)
		elif action in ["bandage","antiseptic","clinic_treatment"]: gain("medicine",2)
	announce("Acción realizada" if ok else "Sin recursos, fuera de alcance o acción innecesaria")
	return ok

func step(delta: float,position: Vector2,supplies: Supplies,moving: bool,sprinting: bool,rest_requested: bool,safe: bool,weather_value: int = 0,hour_value: float = 12.0) -> void:
	survival_time += clampf(delta,0.0,0.25)
	var bonus: float = refuge.rest_bonus(supplies,position)
	weather = weather_value
	hour = hour_value
	needs.step(delta,moving,sprinting,rest_requested and not moving and safe and bonus>0.0,maxf(1.0,bonus),weather,hour,bonus>=2.0)
	if weather>=2 and bonus>0.0:
		var site: String = gathering.nearby(supplies,position)
		if refuge.camps.has(site): rain_collected[site] = minf(8.0,float(rain_collected.get(site,0.0))+delta*(2.5 if campsystems.built(site,"collector") else 1.0))
	feedback_time = maxf(0.0,feedback_time-delta)

func movement_factor() -> float:
	var burden: float = inventory.weight()/maxf(0.1,inventory.capacity)
	return needs.movement_factor()*lerpf(1.0,0.72,smoothstep(0.65,1.0,burden))

func weapon_profile() -> Dictionary:
	return Weapons.get_profile(equipped)

func gain(skill: String,amount: int) -> void:
	if skills.has(skill): skills[skill] = mini(1000,int(skills[skill])+amount)

func level(skill: String) -> int:
	return mini(10,1+floori(float(skills.get(skill,0))/100.0))

func wear_weapon() -> void:
	durability[equipped] = maxf(0.0,float(durability[equipped])-1.5*(1.0-0.04*(level("crafting")-1)))
	gain("combat",2)

func melee_damage() -> float:
	return float(weapon_profile().damage)*lerpf(0.40,1.0,float(durability[equipped])/100.0)*(1.0+0.025*(level("combat")-1))

var interiors = preload("res://scripts/open_world/survival/interior_state.gd").new()

func snapshot() -> Dictionary:
	return {"version":1,"inventory":inventory.snapshot(),"needs":needs.snapshot(),"camps":refuge.snapshot(),"equipped":equipped,"rain_collected":rain_collected.duplicate(),"nature":nature.snapshot(),"camp_systems":campsystems.snapshot(),"survival_time":survival_time,"skills":skills.duplicate(),"durability":durability.duplicate(),"profession":profession,"transport":transport.snapshot(),"interiors":interiors.snapshot()}
