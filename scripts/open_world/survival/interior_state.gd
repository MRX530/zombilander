extends RefCounted
const Inventory = preload("res://scripts/open_world/survival/inventory.gd")
const Supplies = preload("res://scripts/open_world/survivors/supply_sites.gd")
const STATES: Array[String] = ["closed","open","barred","broken"]
const SLOTS: Array[String] = ["pantry","wardrobe","cabinet","cooler","shelves","stockroom","crate","counter","medicine","cold_storage","fasteners","materials","chemicals","pallets","dispatch","triage","medical_locker","staff_room","basement_stock","upper_locker","roof_cache"]
var doors: Dictionary = {}
var searched: Dictionary = {}
var explored: Dictionary = {}
# New optional field; old saves have no fixture overrides.
const FIXTURES: Array[String] = ["kitchen","bedroom","stockroom","dispensary","materials","staff","consultation","window_left","window_right","upper_door","window_upper_left","window_upper_right"]
var fixtures: Dictionary = {}
const Damage = preload("res://scripts/open_world/survival/interior_damage.gd")
var furniture_damage: Dictionary = {}
const Occupation = preload("res://scripts/open_world/survival/building_occupation.gd")
var occupation = Occupation.new()

func discover(site: String,day: int) -> bool:
	if site.is_empty() or explored.has(site): return false
	explored[site] = maxi(1,day)
	return true

func set_prop(site: String,id: String,record: Dictionary) -> void:
	if not furniture_damage.has(site): furniture_damage[site] = {}
	furniture_damage[site][id] = record.duplicate()

func fixture(site: String,id: String) -> String:
	return fixtures.get(site,{}).get(id,"closed" if id.begins_with("window_") else "open")

func operate_fixture(site: String,id: String,action: String) -> bool:
	if site.is_empty() or not FIXTURES.has(id): return false
	var state: String = fixture(site,id)
	if state=="broken": return false
	var next: String = state
	match action:
		"door_toggle":
			if state=="barred": return false
			next = "closed" if state=="open" else "open"
		"door_bar":
			if state=="open": return false
			next = "closed" if state=="barred" else "barred"
		"door_force":
			if state=="open": return false
			next = "broken"
		_: return false
	if not fixtures.has(site): fixtures[site] = {}
	fixtures[site][id] = next
	return true

func door(site: String) -> String:
	return doors.get(site,"closed")

func operate(site: String,action: String,inside: bool) -> bool:
	var state := door(site)
	if state=="broken": return false
	match action:
		"door_toggle":
			if state=="barred":
				if not inside and occupation.owner(site)==Occupation.PLAYER:
					occupation.remove_barricade(site)
					doors[site] = "open"
					return true
				return false
			doors[site] = "closed" if state=="open" else "open"
		"door_bar":
			if not inside or state=="open": return false
			if state=="barred": occupation.remove_barricade(site)
			doors[site] = "closed" if state=="barred" else "barred"
		"door_force":
			if state=="open": return false
			if occupation.weaken(site) and occupation.strength(site)>0: return true
			doors[site] = "broken"
		_: return false
	return true

func loot(site: String,slot: String,items: Array,specific: String,inventory: Inventory,supplies: Supplies) -> String:
	if not SLOTS.has(slot) or not supplies.active.has(site): return ""
	if not searched.has(site): searched[site] = {}
	searched[site][slot] = true
	for item in items:
		if not specific.is_empty() and item!=specific: continue
		if int(supplies.stores.get(site,{}).get(item,0))<=0 or not inventory.add(item): continue
		if supplies.take(site,item): return item
		inventory.remove(item)
	return ""

func snapshot() -> Dictionary:
	return {"doors":doors.duplicate(),"searched":searched.duplicate(true),"explored":explored.duplicate(),"fixtures":fixtures.duplicate(true),"furniture_damage":furniture_damage.duplicate(true),"occupation":occupation.snapshot()}

func restore(data,stores: Dictionary) -> bool:
	if not data is Dictionary: return false
	var saved_doors = data.get("doors",{})
	var saved_search = data.get("searched",{})
	var saved_explored = data.get("explored",{})
	if not saved_explored is Dictionary or saved_explored.size()>stores.size(): return false
	for site in saved_explored:
		if not stores.has(site) or not saved_explored[site] is int or saved_explored[site]<1 or saved_explored[site]>1000000000: return false
	if not saved_doors is Dictionary or not saved_search is Dictionary: return false
	for site in saved_doors:
		if not stores.has(site) or saved_doors[site] not in STATES: return false
	for site in saved_search:
		if not stores.has(site) or not saved_search[site] is Dictionary: return false
		for slot in saved_search[site]:
			if slot not in SLOTS or saved_search[site][slot]!=true: return false
	var saved_fixtures = data.get("fixtures",{})
	if not saved_fixtures is Dictionary: return false
	for site in saved_fixtures:
		if not stores.has(site) or not saved_fixtures[site] is Dictionary: return false
		for id in saved_fixtures[site]:
			if id not in FIXTURES or saved_fixtures[site][id] not in STATES: return false
	var saved_damage = data.get("furniture_damage",{})
	if not saved_damage is Dictionary: return false
	for site in saved_damage:
		if not stores.has(site) or not saved_damage[site] is Dictionary or saved_damage[site].size()>Damage.IDS.size(): return false
		for id in saved_damage[site]:
			var entry = saved_damage[site][id]
			if id not in Damage.IDS or not entry is Dictionary or entry.size()!=2: return false
			var offset = entry.get("offset")
			var hits = entry.get("hits")
			if not offset is Vector2i or not hits is int: return false
			if absi(offset.x)>Damage.MAX_OFFSET or absi(offset.y)>Damage.MAX_OFFSET or hits<0 or hits>Damage.MAX_HITS: return false
	var staged = Occupation.new()
	if not staged.restore(data.get("occupation",{}),stores,saved_doors): return false
	occupation = staged
	furniture_damage = saved_damage.duplicate(true)
	fixtures = saved_fixtures.duplicate(true)
	doors = saved_doors.duplicate()
	searched = saved_search.duplicate(true)
	explored = saved_explored.duplicate()
	return true
