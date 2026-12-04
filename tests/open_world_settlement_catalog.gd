extends SceneTree
const Catalog = preload("res://scripts/open_world/generation/settlement_catalog.gd")
const Layout = preload("res://scripts/open_world/generation/settlement_layout.gd")
const Generator = preload("res://scripts/open_world/generation/chunk_generator.gd")
const State = preload("res://scripts/open_world/persistence/chunk_state.gd")
const Codec = preload("res://scripts/open_world/persistence/save_codec.gd")
const Grid = preload("res://scripts/open_world/core/chunk_coordinates.gd")
var checks: int = 0
var failures: int = 0
func check(ok: bool,label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+label)
func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var catalog = Catalog.new(194)
	var same = Catalog.new(194)
	var different = Catalog.new(195)
	var layout = Layout.new(194)
	var ids: Dictionary = {}
	var observed: Dictionary = {}
	var stable: bool = true
	var unchanged: bool = true
	var exhaustive: bool = true
	var negative: bool = false
	var varied: bool = false
	var outlying: bool = false
	var isolated: bool = false
	var singleton: Dictionary = {}
	for x in range(-6,7):
		for y in range(-6,7):
			var cell = Vector2i(x,y)
			var legacy: Array[Dictionary] = layout.describe(cell)
			var generated: Dictionary = Generator.generate(194,cell)
			if generated.buildings!=legacy: unchanged = false
			var index: Dictionary = generated.settlement_membership
			if index.size()!=legacy.size() or index!=same.memberships(legacy): exhaustive = false
			for building in legacy:
				var id: String = catalog.id_for_building(building)
				if index.get(building.id)!=id or observed.has(building.id): exhaustive = false
				observed[building.id] = id
				if id!="": ids[id] = true
				else:
					isolated = true
					singleton = building
				if cell.x<0 or cell.y<0: negative = true
				if id.begins_with("settlement:paraje:"): outlying = true
	check(unchanged,"existing lot descriptors and positions unchanged")
	check(exhaustive and not observed.is_empty(),"every building has an index entry, empty or exactly one membership")
	check(isolated and not singleton.is_empty() and catalog.describe(catalog.raw_id(singleton)).is_empty(),"isolated roadside lot is not a settlement")
	check(negative and outlying,"negative and outlying cells covered")
	var members: Dictionary = {}
	var records: Dictionary = {}
	var multi_cell: bool = false
	var valid: bool = true
	for id in ids:
		var record: Dictionary = catalog.describe(id)
		if record.is_empty():
			valid = false
			continue
		records[id] = record
		if (id.begins_with("settlement:paraje:") and record.size<2) or record.size!=record.building_ids.size() or record.size>Catalog.MAX_BUILDINGS or record.size<=0: valid = false
		if record.cells.size()>Catalog.MAX_JUNCTION_CELLS or record.counts.house+record.counts.shop+record.counts.warehouse!=record.size: valid = false
		if record.id!=id or record.version!=Catalog.DESCRIPTOR_VERSION or record.name.is_empty() or not record.bounds.has_point(record.center): valid = false
		if record.cells.size()>1: multi_cell = true
		var expected_anchor: Vector2 = Vector2(record.anchor)*128.0+Vector2(16,16) if id.begins_with("settlement:junction:") else Vector2(record.anchor)*32.0+Vector2(16,16)
		if record.anchor_position!=expected_anchor or record!=catalog.describe(id,false): valid = false
		var rng = RandomNumberGenerator.new()
		rng.seed = hash([194,id.get_slice(":",1),record.anchor.x,record.anchor.y,0x5e701])
		if record.name!="%s %s" % [record.kind.capitalize(),Catalog.NAMES[rng.randi_range(0,Catalog.NAMES.size()-1)]]: valid = false
		for cell in record.cells:
			for building in layout.describe(cell):
				if catalog.id_for_building(building)!=id: continue
				if not record.building_ids.has(building.id) or not record.bounds.has_point(building.position): valid = false
		for bid in record.building_ids:
			if members.has(bid): valid = false
			members[bid] = id
		if different.describe(id)!=record: varied = true
	# Reverse discovery order and regenerate without sharing caches.
	var reversed: Array = ids.keys()
	reversed.reverse()
	for id in reversed:
		if same.describe(id)!=records.get(id,{}): stable = false
	for bid in observed:
		if members.get(bid,"")!=observed[bid]: valid = false
	check(valid,"complete descriptors, size, types, bounds and no duplicate memberships")
	check(multi_cell,"at least one settlement spans chunk boundaries")
	check(stable and varied,"order independence, seed stability and diversity")
	# Real generated descriptors, no synthetic cache entries. Fill LRU beyond capacity.
	var lru = Catalog.new(194)
	var filled: Array[String] = []
	for x in range(-20,21):
		if filled.size()>Catalog.CACHE_LIMIT: break
		for y in range(-20,21):
			var id: String = "settlement:junction:%d:%d" % [x,y]
			var record: Dictionary = lru.describe(id)
			if record.is_empty(): continue
			filled.append(id)
			if filled.size()==Catalog.CACHE_LIMIT:
				var keep: Dictionary = lru.describe(filled[0])
				keep.building_ids.clear()
				check(lru.describe(filled[0])==lru.describe(filled[0],false),"cache deep-copy isolation and uncached equality")
			if filled.size()>Catalog.CACHE_LIMIT: break
	check(filled.size()>Catalog.CACHE_LIMIT and lru.cache.size()==Catalog.CACHE_LIMIT and lru.cache.has(filled[0]) and not lru.cache.has(filled[1]),"LRU capacity and recently used entry retained")
	check(lru.cache_hits>=2,"cache hit accounting")
	check(Catalog.nucleus_at(Vector2(-112,-112))==Vector2i(-1,-1),"negative road nucleus")
	for bad in ["","settlement:junction:0","settlement:bad:0:0","settlement:junction:+1:0","settlement:paraje:01:0","settlement:paraje:999999999999:0","settlement:paraje:0:no"]:
		check(catalog.describe(bad).is_empty(),"reject malformed ID: "+bad)
	# A v1 snapshot predating SET01 contains only population state. The new
	# reverse index is regenerated after reload, not stored or migrated.
	var state = State.new(194)
	var test_cell = Vector2i(-2,1)
	state.load_cell(test_cell)
	var before: Dictionary = state.active[test_cell].settlement_membership.duplicate()
	var old: Dictionary = {"version":1,"seed":194,"populations":{test_cell:state.active[test_cell].zombies.duplicate(true)}}
	check(state.snapshot()==old,"legacy population save schema unchanged")
	var decoded: Dictionary = Codec.decode(Codec.encode(old))
	var restored = State.new(1)
	check(decoded==old and restored.restore(decoded),"v1 save binary roundtrip")
	restored.load_cell(test_cell)
	check(restored.active[test_cell].settlement_membership==before and restored.active[test_cell].buildings==layout.describe(test_cell),"legacy reload regenerates identical settlement membership")
	var broken: Dictionary = old.duplicate(true)
	broken.populations["invalid"] = {}
	check(not restored.restore(broken) and restored.active.has(test_cell),"corrupt v1 save rejected without changing active chunk")
	var bytes: PackedByteArray = Codec.encode(old)
	bytes[bytes.size()-1] = bytes[bytes.size()-1]^1
	check(Codec.decode(bytes).is_empty(),"corrupt binary rejected")
	print("SET01 settlement catalog: %d checks, %d failures" % [checks,failures])
	quit(0 if failures==0 else 1)
