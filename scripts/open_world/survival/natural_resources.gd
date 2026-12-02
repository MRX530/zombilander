extends RefCounted
## Finite deterministic gathering and recoverable hunt yields. Indexed by chunk.
const Grid = preload("res://scripts/open_world/core/chunk_coordinates.gd")
const Inventory = preload("res://scripts/open_world/survival/inventory.gd")
const REACH: float = 2.4
const MAX_RECORDS: int = 100000
var depleted: Dictionary = {}
var carcasses: Dictionary = {}

func record_hunt(id: String,position: Vector2,kind: String) -> void:
	if kind not in ["pig","chicken"]: return
	var cell: Vector2i = Grid.cell_at(position)
	if not carcasses.has(cell): carcasses[cell] = {}
	if not carcasses[cell].has(id):
		carcasses[cell][id] = {"position":position,"remaining":3 if kind=="pig" else 1}

func nearby(terrain,position: Vector2,clear_line: Callable) -> Dictionary:
	var best: Dictionary = {}
	var distance: float = REACH*REACH
	var lo: Vector2i = Grid.cell_at(position-Vector2.ONE*REACH)
	var hi: Vector2i = Grid.cell_at(position+Vector2.ONE*REACH)
	for x in range(lo.x,hi.x+1):
		for y in range(lo.y,hi.y+1):
			var cell = Vector2i(x,y)
			if not terrain.presented.has(cell): continue
			for id in carcasses.get(cell,{}):
				var record: Dictionary = carcasses[cell][id]
				var d: float = position.distance_squared_to(record.position)
				if d<distance and clear_line.call(position,record.position):
					distance = d
					best = {"id":id,"cell":cell,"position":record.position,"item":"raw_meat","kind":"carcass","remaining":record.remaining}
			var node: Node3D = terrain.presented[cell]
			for record in node.get_meta("trees",[]):
				var id: String = record.id
				var left: int = 2-int(depleted.get(id,0))
				var p: Vector2 = record.position
				# Tree center is solid. Check reach to the near edge, not through trunk.
				var d: float = position.distance_squared_to(p)
				if left>0 and d<distance:
					var near_edge: Vector2 = p+(position-p).normalized()*0.65
					if clear_line.call(position,near_edge):
						distance = d
						best = {"id":id,"cell":cell,"position":p,"item":"wood","kind":"tree","remaining":left}
			var flowers: Array = node.get_meta("cover_data",{}).get("flowers",[])
			for index in range(flowers.size()):
				var p: Vector2 = flowers[index].position
				var id: String = "herb:%d:%d:%d" % [cell.x,cell.y,index]
				var d: float = position.distance_squared_to(p)
				if not depleted.has(id) and d<distance and clear_line.call(position,p):
					distance = d
					best = {"id":id,"cell":cell,"position":p,"item":"herbs","kind":"herb","remaining":1}
	return best

func collect(inventory: Inventory,record: Dictionary) -> bool:
	if record.is_empty(): return false
	var id: String = record.id
	var cell: Vector2i = record.cell
	if record.kind=="carcass":
		if not carcasses.has(cell) or not carcasses[cell].has(id): return false
		if not inventory.add("raw_meat"): return false
		carcasses[cell][id].remaining -= 1
		if carcasses[cell][id].remaining<=0:
			carcasses[cell].erase(id)
			if carcasses[cell].is_empty(): carcasses.erase(cell)
		return true
	var limit: int = 2 if record.kind=="tree" else 1
	var taken: int = int(depleted.get(id,0))
	if taken>=limit or not inventory.add(record.item): return false
	depleted[id] = taken+1
	return true

func snapshot() -> Dictionary:
	return {"depleted":depleted.duplicate(),"carcasses":carcasses.duplicate(true)}
