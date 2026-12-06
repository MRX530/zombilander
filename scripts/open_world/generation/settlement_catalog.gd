extends RefCounted
## SET01: deterministic, derived settlement identity. No mutable world state.
const Grid = preload("res://scripts/open_world/core/chunk_coordinates.gd")
const Layout = preload("res://scripts/open_world/generation/settlement_layout.gd")
const Roads = preload("res://scripts/open_world/generation/road_network.gd")
const DESCRIPTOR_VERSION: int = 2
const CACHE_LIMIT: int = 64
var cache: Dictionary = {}
var lru: Array[String] = []
var cache_hits: int = 0
var cache_misses: int = 0
const Pilot = preload("res://scripts/open_world/generation/pilot_town.gd")
const JUNCTION_CHUNKS: int = 4
const JUNCTION_SCAN_RADIUS: int = 2
const MAX_JUNCTION_CELLS: int = 25
const MAX_BUILDINGS: int = MAX_JUNCTION_CELLS*Layout.MAX_BUILDINGS
const MAX_CELL_COORD: int = 4000000
const NAMES: Array[String] = ["Los Almendros","La Ceiba","El Higüero","Los Mangos","La Guama","El Caimito","La Sabana","Los Jobos","El Naranjal","La Yagüita","Las Palmas","El Guayabal","Los Cocos","La Cañada","El Mamey","El Jagüey"]
var world_seed: int
var layout: Layout

func _init(seed_value: int = 1,existing_layout: Layout = null) -> void:
	world_seed = seed_value
	layout = existing_layout if existing_layout!=null and existing_layout.world_seed==seed_value else Layout.new(seed_value)

static func nucleus_at(position: Vector2) -> Vector2i:
	return Vector2i(roundi((position.x-Roads.OFFSET)/Roads.INTERVAL),roundi((position.y-Roads.OFFSET)/Roads.INTERVAL))

## Takes an unchanged building descriptor from Layout.describe().
## Raw spatial assignment; singleton parajes are filtered by memberships/describe.
func raw_id(building: Dictionary) -> String:
	if building.has("settlement_id"): return building.settlement_id
	var p: Vector2 = building.position
	if layout.neighborhood_at(p)>0.0:
		var nucleus: Vector2i = nucleus_at(p)
		return "settlement:junction:%d:%d" % [nucleus.x,nucleus.y]
	var cell: Vector2i = building.cell
	return "settlement:paraje:%d:%d" % [cell.x,cell.y]

func id_for_building(building: Dictionary) -> String:
	var id: String = raw_id(building)
	if id.begins_with("settlement:junction:"): return id
	return id if not describe(id).is_empty() else ""

## Complete original chunk lot list required. No neighboring generation.
func memberships(buildings: Array[Dictionary]) -> Dictionary:
	var result: Dictionary = {}
	var counts: Dictionary = {}
	for building in buildings:
		var id: String = raw_id(building)
		result[building.id] = id
		if id.begins_with("settlement:paraje:"): counts[id] = int(counts.get(id,0))+1
	for bid in result:
		var id: String = result[bid]
		if counts.has(id) and counts[id]<2: result[bid] = ""
	return result

## Caller receives a deep copy, so mutable dictionaries cannot poison the cache.
func describe(id: String,use_cache: bool = true,lot_cache: Dictionary = {}) -> Dictionary:
	if use_cache and cache.has(id):
		cache_hits += 1
		lru.erase(id)
		lru.append(id)
		return cache[id].duplicate(true)
	cache_misses += 1
	var result: Dictionary = build_descriptor(id,lot_cache)
	if use_cache and not result.is_empty():
		if lru.size()>=CACHE_LIMIT: cache.erase(lru.pop_front())
		cache[id] = result.duplicate(true)
		lru.append(id)
	return result

## Full descriptor independent of loaded chunks, no simulation side effects.
func build_descriptor(id: String,lot_cache: Dictionary = {}) -> Dictionary:
	var parts: PackedStringArray = id.split(":")
	if parts.size()!=4 or parts[0]!="settlement" or parts[1] not in ["junction","paraje"]: return {}
	if not parts[2].is_valid_int() or not parts[3].is_valid_int(): return {}
	var x: int = parts[2].to_int()
	var y: int = parts[3].to_int()
	var limit: int = floori(float(MAX_CELL_COORD)/JUNCTION_CHUNKS) if parts[1]=="junction" else MAX_CELL_COORD
	if x < -limit or x > limit or y < -limit or y > limit: return {}
	if id!="settlement:%s:%d:%d" % [parts[1],x,y]: return {}
	var anchor = Vector2i(x,y)
	var center_cell: Vector2i = anchor*JUNCTION_CHUNKS if parts[1]=="junction" else anchor
	var radius: int = JUNCTION_SCAN_RADIUS if parts[1]=="junction" else 0
	var building_ids: Array[String] = []
	var cells: Array[Vector2i] = []
	var counts: Dictionary = {"house":0,"shop":0,"warehouse":0}
	var sum: Vector2 = Vector2.ZERO
	var bounds = Rect2()
	# Canonical x/y/plot order regardless of discovery or streaming order.
	var scan := Rect2i(center_cell-Vector2i.ONE*radius,Vector2i.ONE*(2*radius+1))
	if id==Pilot.SITE_ID and layout.pilot!=null: scan = Pilot.AREA
	for cx in range(scan.position.x,scan.end.x):
		for cy in range(scan.position.y,scan.end.y):
			var cell = Vector2i(cx,cy)
			var included: bool = false
			var lots: Array[Dictionary] = layout.describe(cell)
			for building in lots:
				if raw_id(building)!=id or building.id in building_ids: continue
				var p: Vector2 = building.position
				var footprint: Vector2 = building.footprint
				var rect = Rect2(p-footprint*0.5,footprint)
				bounds = rect if building_ids.is_empty() else bounds.merge(rect)
				sum += p
				building_ids.append(building.id)
				counts[building.kind] = int(counts.get(building.kind,0))+1
				included = true
			if included:
				cells.append(cell)
				lot_cache[cell] = lots
	if building_ids.is_empty() or (parts[1]=="paraje" and building_ids.size()<2): return {}
	var size: int = building_ids.size()
	var kind: String = "paraje"
	if parts[1]=="junction":
		if size>=6: kind = "barrio"
		elif counts.shop>0: kind = "colmado"
		elif size>=2: kind = "sector"
	# Separate name stream: never consume any of the original lot RNG.
	var rng = RandomNumberGenerator.new()
	rng.seed = hash([world_seed,parts[1],anchor.x,anchor.y,0x5e701])
	var name: String = "%s %s" % [kind.capitalize(),NAMES[rng.randi_range(0,NAMES.size()-1)]]
	var anchor_position: Vector2 = Vector2(anchor)*Roads.INTERVAL+Vector2.ONE*Roads.OFFSET if parts[1]=="junction" else (Vector2(anchor)+Vector2(0.5,0.5))*Grid.CHUNK_SIZE
	if id==Pilot.SITE_ID and layout.pilot!=null: name = "Las Palmas"
	return {"version":DESCRIPTOR_VERSION,"id":id,"name":name,"kind":kind,"anchor":anchor,"anchor_position":anchor_position,"center":sum/float(size),"bounds":bounds,"size":size,"building_ids":building_ids,"cells":cells,"counts":counts}
