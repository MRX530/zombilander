extends RefCounted
## Camp improvements, storage and production. No per-camp frame processing.
const Inventory = preload("res://scripts/open_world/survival/inventory.gd")
const COSTS = {"storage":{"wood":3,"scrap":1},"workbench":{"wood":3,"scrap":3},"garden":{"wood":2,"scrap":1},"coop":{"wood":3,"cloth":2},"collector":{"scrap":3,"cloth":1},"generator":{"scrap":6,"wood":2},"clinic":{"wood":2,"cloth":3,"scrap":2}}
const LABELS = {"storage":"Almacén","workbench":"Banco de trabajo","garden":"Huerto","coop":"Gallinero","collector":"Recolector","generator":"Generador","clinic":"Puesto médico"}
const STORE_LIMIT: float = 60.0
var records: Dictionary = {}

func record(site: String) -> Dictionary:
	if not records.has(site):
		records[site] = {"modules":{},"stock":{},"crop_at":-1.0,"crop_ready":-1.0,"chickens":0,"eggs_at":-1.0,"power_until":0.0}
	return records[site]

func built(site: String,module: String) -> bool:
	return records.has(site) and records[site].modules.has(module)

func build(site: String,module: String,inventory: Inventory) -> bool:
	if site.is_empty() or not COSTS.has(module) or built(site,module): return false
	if not inventory.transact(COSTS[module],{}): return false
	record(site).modules[module] = true
	return true

func transfer(site: String,item: String,inventory: Inventory,deposit: bool) -> bool:
	if not built(site,"storage") or not Inventory.WEIGHTS.has(item) or item in ["axe","spear","reinforced_bat"]: return false
	var stock: Dictionary = records[site].stock
	if deposit:
		if inventory.weight_of(stock)+float(Inventory.WEIGHTS[item])>STORE_LIMIT or not inventory.remove(item): return false
		stock[item] = int(stock.get(item,0))+1
	else:
		if int(stock.get(item,0))<=0 or not inventory.add(item): return false
		stock[item] -= 1
		if stock[item]==0: stock.erase(item)
	return true

func act(site: String,action: String,inventory: Inventory,now: float) -> bool:
	if site.is_empty(): return false
	if action.begins_with("build_"): return build(site,action.trim_prefix("build_"),inventory)
	if action.begins_with("store_"): return transfer(site,action.trim_prefix("store_"),inventory,true)
	if action.begins_with("take_"): return transfer(site,action.trim_prefix("take_"),inventory,false)
	if action in ["plant","water_crop","harvest"]:
		if not built(site,"garden"): return false
		var r: Dictionary = records[site]
		match action:
			"plant":
				if r.crop_at>=0.0 or not inventory.remove("seeds"): return false
				r.crop_at = now
				r.crop_ready = -1.0
			"water_crop":
				if r.crop_at<0.0 or r.crop_ready>=0.0 or not inventory.remove("water"): return false
				r.crop_ready = now+180.0
			"harvest":
				if r.crop_ready<0.0 or now<r.crop_ready or not inventory.transact({},{"food":3,"seeds":1}): return false
				r.crop_at = -1.0
				r.crop_ready = -1.0
		return true
	if action=="feed_chickens":
		if not built(site,"coop"): return false
		var r: Dictionary = records[site]
		if r.chickens<=0 or r.eggs_at>=0.0 or not inventory.remove("food"): return false
		r.eggs_at = now+120.0
		return true
	if action=="collect_eggs":
		if not built(site,"coop"): return false
		var r: Dictionary = records[site]
		if r.eggs_at<0.0 or now<r.eggs_at or not inventory.add("food",r.chickens): return false
		r.eggs_at = -1.0
		return true
	if action=="fuel_generator":
		if not built(site,"generator"): return false
		var r: Dictionary = records[site]
		if now<r.power_until or not inventory.remove("fuel"): return false
		r.power_until = now+240.0
		return true
	return false

func accept_chicken(site: String) -> bool:
	if not built(site,"coop") or records[site].chickens>=3: return false
	records[site].chickens += 1
	return true

func powered(site: String,now: float) -> bool:
	return built(site,"generator") and now<records[site].power_until

func snapshot() -> Dictionary:
	return records.duplicate(true)

func restore(value,camps: Dictionary,inventory: Inventory) -> bool:
	if not value is Dictionary or value.size()>camps.size(): return false
	for site in value:
		if not camps.has(site) or not value[site] is Dictionary: return false
		var r: Dictionary = value[site]
		if not r.get("modules") is Dictionary or not r.get("stock") is Dictionary: return false
		for module in r.modules:
			if not COSTS.has(module) or r.modules[module]!=true: return false
		for item in r.stock:
			if not Inventory.WEIGHTS.has(item) or item in ["axe","spear","reinforced_bat"] or not r.stock[item] is int or r.stock[item]<=0: return false
		if inventory.weight_of(r.stock)>STORE_LIMIT+0.001 or (not r.modules.has("storage") and not r.stock.is_empty()): return false
		for key in ["crop_at","crop_ready","eggs_at","power_until"]:
			var v = r.get(key)
			if not (v is int or v is float) or not is_finite(float(v)) or float(v)<-1.0 or float(v)>1.0e12: return false
		if not r.get("chickens") is int or r.chickens<0 or r.chickens>3: return false
		if (r.crop_at>=0.0 or r.crop_ready>=0.0) and not r.modules.has("garden"): return false
		if (r.chickens>0 or r.eggs_at>=0.0) and not r.modules.has("coop"): return false
		if r.crop_ready>=0.0 and (r.crop_at<0.0 or r.crop_ready<r.crop_at): return false
		if r.eggs_at>=0.0 and r.chickens<=0: return false
	records = value.duplicate(true)
	return true
