extends RefCounted
## Durable building conditions. A fire changes the existing inventory once.
const World = preload("res://scripts/open_world/chunk_world.gd")
const Sites = preload("res://scripts/open_world/survivors/supply_sites.gd")
const Journal = preload("res://scripts/open_world/simulation/event_journal.gd")
const Weather = preload("res://scripts/open_world/environment/ambient_conditions.gd")
const FIRST_EVENT := 96
const EVENT_INTERVAL := 108
const DURATION := 26
const MAX_SCARS := 32
const FLAMMABLE := ["food","wood","cloth","herbs","seeds","fuel"]
var records: Dictionary = {}
var active_site: String = ""
var next_event: int = FIRST_EVENT

func tick(world: World,stock: Sites,now: int,journal: Journal,camps: Dictionary,occupied: String) -> void:
	if not active_site.is_empty():
		var fire: Dictionary = records[active_site]
		if now>=int(fire.started)+DURATION:
			burn_out(stock,now,journal)
		elif (now-int(fire.started))%4==0:
			world.noise.append_event({"position":fire.entrance,"radius":24.0,"remaining":3.0})
		return
	if now<next_event or records.size()>=MAX_SCARS: return
	next_event = now+EVENT_INTERVAL
	if Weather.weather_at(world.world_seed,now)>=2: return
	var selected := ""
	var ranking: int = 0
	var candidates: Dictionary = stock.active
	if world.profile!=null and world.profile.population_revision>=3:
		candidates = {}
		var known: Array[Vector2i] = world.state.known_cells
		for i in range(mini(8,known.size())):
			var cell: Vector2i = known[posmod(hash([world.world_seed,now,i,0x155f]),known.size())]
			for building in world.generate(cell).buildings:
				if building.kind in ["shop","warehouse"] and stock.stores.has(building.id):
					candidates[building.id] = {"cell":cell,"kind":building.kind,"position":Sites.entrance(building)}
	for site in candidates:
		if site==occupied or camps.has(site) or records.has(site): continue
		var entry: Dictionary = candidates[site]
		if entry.get("kind","") not in ["shop","warehouse"]: continue
		var goods: Dictionary = stock.stores[site]
		if int(goods.get("food",0))+int(goods.get("wood",0))+int(goods.get("cloth",0))<3: continue
		var rank := hash([world.world_seed,now,site])
		if selected.is_empty() or rank<ranking or (rank==ranking and site<selected):
			selected = site
			ranking = rank
	if selected.is_empty(): return
	var source: Dictionary = candidates[selected]
	active_site = selected
	records[selected] = {"cell":source.cell,"entrance":source.position,"started":now,"burned":false}
	journal.record(now,"building_fire",source.cell,{"site":selected})
	world.noise.append_event({"position":source.position,"radius":24.0,"remaining":3.0})

func burn_out(stock: Sites,now: int,journal: Journal) -> void:
	var fire: Dictionary = records[active_site]
	var goods: Dictionary = stock.stores[active_site]
	var lost: Dictionary = {}
	for item in FLAMMABLE:
		var amount := ceili(float(goods.get(item,0))*0.5)
		if amount<=0: continue
		goods[item] -= amount
		lost[item] = amount
	fire.burned = true
	journal.record(now,"building_burned",fire.cell,{"site":active_site,"lost":lost})
	active_site = ""

func burning(site: String) -> bool:
	return not active_site.is_empty() and site==active_site

func heat(at: Vector2) -> float:
	if active_site.is_empty(): return 0.0
	var distance: float = at.distance_to(records[active_site].entrance)
	return 2.6*(1.0-smoothstep(2.0,6.0,distance))

func snapshot() -> Dictionary:
	return {"records":records.duplicate(true),"active":active_site,"next":next_event}

func restore(data,world: World,stock: Sites,now: int) -> bool:
	if not data is Dictionary: return false
	var saved = data.get("records",{})
	var active = data.get("active","")
	var next = data.get("next",FIRST_EVENT)
	if not saved is Dictionary or saved.size()>MAX_SCARS or not active is String or not next is int or next<0: return false
	if not active.is_empty() and not saved.has(active): return false
	for site in saved:
		var entry = saved[site]
		if not site is String or not stock.stores.has(site) or not entry is Dictionary: return false
		if not entry.get("cell") is Vector2i or not world.permits(entry.cell) or not world.state.known.has(entry.cell): return false
		if not entry.get("entrance") is Vector2 or not entry.entrance.is_finite() or not entry.get("started") is int: return false
		if entry.started<0 or entry.started>now or not entry.get("burned") is bool: return false
		if entry.burned!=(site!=active) or entry.burned!=(now>=int(entry.started)+DURATION): return false
		var matches := false
		for building in world.generate(entry.cell).buildings:
			if building.id==site and Sites.entrance(building).is_equal_approx(entry.entrance):
				matches = true
				break
		if not matches: return false
	records = saved.duplicate(true)
	active_site = active
	next_event = next
	return true
