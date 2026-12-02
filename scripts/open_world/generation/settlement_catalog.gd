extends RefCounted
## SET01: deterministic, derived settlement identity. No mutable world state.
const Grid = preload("res://scripts/open_world/core/chunk_coordinates.gd")
const Layout = preload("res://scripts/open_world/generation/settlement_layout.gd")
const Roads = preload("res://scripts/open_world/generation/road_network.gd")
const DESCRIPTOR_VERSION: int = 1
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
## Every building has exactly one ID, including isolated roadside lots.
func id_for_building(building: Dictionary) -> String:
	var p: Vector2 = building.position
	if layout.neighborhood_at(p)>0.0:
		var nucleus: Vector2i = nucleus_at(p)
		return "settlement:junction:%d:%d" % [nucleus.x,nucleus.y]
	var cell: Vector2i = building.cell
	return "settlement:paraje:%d:%d" % [cell.x,cell.y]

## Cheap per-chunk reverse index. No neighboring chunk generation.
func memberships(buildings: Array[Dictionary]) -> Dictionary:
	var result: Dictionary = {}
	for building in buildings: result[building.id] = id_for_building(building)
	return result

## Full descriptor is materialized on demand, never from the loaded chunk set.
## Invalid/empty IDs return {}. No cache, no I/O and no simulation side effects.
func describe(id: String) -> Dictionary:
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
	for cx in range(center_cell.x-radius,center_cell.x+radius+1):
		for cy in range(center_cell.y-radius,center_cell.y+radius+1):
			var cell = Vector2i(cx,cy)
			var included: bool = false
			for building in layout.describe(cell):
				if id_for_building(building)!=id: continue
				var p: Vector2 = building.position
				var footprint: Vector2 = building.footprint
				var rect = Rect2(p-footprint*0.5,footprint)
				bounds = rect if building_ids.is_empty() else bounds.merge(rect)
				sum += p
				building_ids.append(building.id)
				counts[building.kind] += 1
				included = true
			if included: cells.append(cell)
	if building_ids.is_empty(): return {}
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
	return {"version":DESCRIPTOR_VERSION,"id":id,"name":name,"kind":kind,"anchor":anchor,"center":sum/float(size),"bounds":bounds,"size":size,"building_ids":building_ids,"cells":cells,"counts":counts}
