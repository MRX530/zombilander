extends RefCounted
## Derived initial roster. No saved state, spawning, resources or faction mutations.
const Profile = preload("res://scripts/open_world/generation/finite_world.gd")
const Layout = preload("res://scripts/open_world/generation/settlement_layout.gd")
const Catalog = preload("res://scripts/open_world/generation/settlement_catalog.gd")
const Traits = preload("res://scripts/open_world/survivors/survivor_traits.gd")
const Supplies = preload("res://scripts/open_world/survivors/supply_sites.gd")
const MAX_RESIDENTS: int = 24
const MAX_CELL_SLOTS: int = 10 # Leaves room for two legacy non-residents.
const CACHE_LIMIT: int = 64
var seed_value: int
var catalog: Catalog
var plans: Dictionary = {}
var order: Array[String] = []
var builds: int = 0
var last_cells_scanned: int = 0

func _init(seed_number: int = 1,world_profile: Profile = null) -> void:
	seed_value = seed_number
	catalog = Catalog.new(seed_number,Layout.new(seed_number,world_profile))
	catalog.layout.cache_descriptions = true

static func origin_of(id: String) -> Dictionary:
	var parts: PackedStringArray = id.split(":")
	if parts.size()!=4 or parts[0]!="human": return {}
	for i in range(1,4):
		if not parts[i].is_valid_int(): return {}
	var x: int = parts[1].to_int()
	var y: int = parts[2].to_int()
	var index: int = parts[3].to_int()
	if x < -Catalog.MAX_CELL_COORD or x > Catalog.MAX_CELL_COORD or y < -Catalog.MAX_CELL_COORD or y > Catalog.MAX_CELL_COORD or index<0 or index>=26: return {}
	if id!="human:%d:%d:%d" % [x,y,index]: return {}
	return {"cell":Vector2i(x,y),"index":index}

static func actor_id(cell: Vector2i,index: int) -> String:
	return "human:%d:%d:%d" % [cell.x,cell.y,index]

func legacy_count(cell: Vector2i,buildings: Array[Dictionary]) -> int:
	if buildings.is_empty(): return 0
	var rng = RandomNumberGenerator.new()
	rng.seed = hash([seed_value,cell.x,cell.y,0x7c31])
	if rng.randf()>0.65: return 0
	return rng.randi_range(1,2)

## Cell budget first, mandatory store/house slots before optional ones.
func slots_for_cell(buildings: Array[Dictionary]) -> Array[Dictionary]:
	var membership: Dictionary = catalog.memberships(buildings)
	var slots: Array[Dictionary] = []
	for b in buildings:
		var id: String = membership[b.id]
		if id=="": continue
		var count: int = 1
		if b.kind=="church" or not b.get("faction_presence",true): continue
		if b.kind=="house": count = 1+posmod(hash([seed_value,b.id,0x5e02]),3)
		elif b.kind=="warehouse": count = posmod(hash([seed_value,b.id,0x5e03]),2)
		for i in range(count):
			var priority: int = 0 if b.kind=="shop" else (1 if b.kind=="house" and i==0 else 2)
			slots.append({"building":b,"settlement":id,"slot":i,"priority":priority-int(b.get("settlement_priority",0))*3})
	slots.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		if a.priority!=b.priority: return a.priority<b.priority
		if a.building.id!=b.building.id: return a.building.id<b.building.id
		return a.slot<b.slot)
	slots.resize(mini(slots.size(),MAX_CELL_SLOTS))
	return slots

func plan(id: String) -> Dictionary:
	if plans.has(id):
		order.erase(id)
		order.append(id)
		return plans[id].duplicate(true)
	builds += 1
	last_cells_scanned = 0
	var lot_cache: Dictionary = {}
	var descriptor: Dictionary = catalog.describe(id,true,lot_cache)
	if descriptor.is_empty(): return {}
	var candidates: Array[Dictionary] = []
	var legacy: Dictionary = {}
	for cell in descriptor.cells:
		last_cells_scanned += 1
		var buildings: Array[Dictionary] = []
		if lot_cache.has(cell): buildings.assign(lot_cache[cell])
		else: buildings = catalog.layout.describe(cell)
		var membership: Dictionary = catalog.memberships(buildings)
		if not buildings.is_empty() and membership[buildings[0].id]==id:
			legacy[cell] = legacy_count(cell,buildings)
		for slot in slots_for_cell(buildings):
			if slot.settlement==id: candidates.append(slot)
	candidates.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		if a.priority!=b.priority: return a.priority<b.priority
		if a.building.id!=b.building.id: return a.building.id<b.building.id
		return a.slot<b.slot)
	var result: Dictionary = {}
	var used_legacy: Dictionary = {}
	for i in range(mini(MAX_RESIDENTS,candidates.size())):
		var slot: Dictionary = candidates[i]
		var b: Dictionary = slot.building
		var cell: Vector2i = b.cell
		var used: int = int(used_legacy.get(cell,0))
		var legacy_id: bool = used<int(legacy.get(cell,0))
		var index: int = used if legacy_id else 2+int(str(b.id).get_slice(":",3))*3+int(slot.slot)
		if legacy_id: used_legacy[cell] = used+1
		var actor: String = actor_id(cell,index)
		var home: Vector2 = Supplies.entrance(b)
		var job: String = Traits.role_for(seed_value,actor)
		if b.kind=="shop": job = "merchant"
		elif b.kind=="warehouse": job = "guard" if posmod(hash([seed_value,actor,0x5e04]),2)==0 else "worker"
		result[actor] = {"id":actor,"settlement":id,"building":b.id,"home":home,"job":job,"bounds":descriptor.bounds,"cell":cell,"legacy":legacy_id,"spawn":home+Vector2(-b.facing.y,b.facing.x)*float(slot.slot)*0.40}
	install_plan(id,result)
	return result

## Import a deterministic result prepared off the main thread.
func install_plan(id: String,result: Dictionary) -> void:
	if plans.has(id):
		order.erase(id)
	elif order.size()>=CACHE_LIMIT:
		plans.erase(order.pop_front())
	plans[id] = result.duplicate(true)
	order.append(id)

## At most one chunk's lot list, then one bounded plan; no global scan.
func settlement_candidate(id: String,buildings: Array[Dictionary]) -> String:
	var origin: Dictionary = origin_of(id)
	if origin.is_empty() or buildings.is_empty(): return ""
	var index: int = origin.index
	var membership: Dictionary = catalog.memberships(buildings)
	if index<2:
		if index>=legacy_count(origin.cell,buildings): return ""
		return membership[buildings[0].id]
	var plot: int = floori(float(index-2)/3.0)
	for b in buildings:
		if int(str(b.id).get_slice(":",3))==plot: return membership[b.id]
	return ""

func assignment(id: String) -> Dictionary:
	var origin: Dictionary = origin_of(id)
	if origin.is_empty(): return {}
	var sid: String = settlement_candidate(id,catalog.layout.describe(origin.cell))
	if sid=="": return {}
	return plan(sid).get(id,{})
