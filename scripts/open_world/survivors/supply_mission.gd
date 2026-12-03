extends RefCounted
## Persistent personal supply objective. Same actor and stock in both LODs.
const Grid = preload("res://scripts/open_world/core/chunk_coordinates.gd")
const Supplies = preload("res://scripts/open_world/survivors/supply_sites.gd")
const MAX_SEARCH: int = 49
const RADIUS: int = 3
const DIRECTIONS: Array[Vector2i] = [Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT,Vector2i.UP]

static func valid_record(value,stocks: Dictionary) -> bool:
	if not value is Dictionary or value.size()!=4: return false
	if not value.get("site") is String or not stocks.has(value.site): return false
	if value.get("resource") not in ["food","water"]: return false
	if not value.get("goal") is Vector2 or not value.goal.is_finite(): return false
	var parts: PackedStringArray = value.site.split(":")
	if parts.size()!=4 or parts[0]!="building" or not parts[1].is_valid_int() or not parts[2].is_valid_int(): return false
	var cell := Vector2i(parts[1].to_int(),parts[2].to_int())
	if Grid.cell_at(value.goal).distance_squared_to(cell)>2: return false
	var issued = value.get("issued")
	return (issued is float or issued is int) and is_finite(float(issued)) and float(issued)>=0.0

static func assign(actor: Dictionary,site: String,resource: String,goal: Vector2) -> void:
	actor["supply_mission"] = {"site":site,"resource":resource,"goal":goal,"issued":float(actor.clock)}

static func current(actor: Dictionary,stocks: Dictionary) -> Dictionary:
	var m: Dictionary = actor.get("supply_mission",{})
	if m.is_empty(): return {}
	if not valid_record(m,stocks) or int(stocks[m.site].get(m.resource,0))<=0 or float(actor.clock)-float(m.issued)>240.0:
		actor.erase("supply_mission")
		return {}
	return m

static func complete(actor: Dictionary,stocks: Dictionary) -> bool:
	var m: Dictionary = current(actor,stocks)
	if m.is_empty() or actor.position.distance_to(m.goal)>1.05: return false
	stocks[m.site][m.resource] -= 1
	actor[m.resource] += 1
	actor.erase("supply_mission")
	return true

static func plan_remote(world,humans,actor: Dictionary,cell: Vector2i,resource: String) -> Dictionary:
	var best: String = ""
	var goal: Vector2 = Vector2.ZERO
	var score: float = INF
	for x in range(-RADIUS,RADIUS+1):
		for y in range(-RADIUS,RADIUS+1):
			var other := cell+Vector2i(x,y)
			if other==cell or world.active.has(other) or not world.changed.has(other) or not humans.visited.has(other): continue
			for i in range(8):
				var site: String = "building:%d:%d:%d" % [other.x,other.y,i]
				var stock: int = int(humans.supplies.stores.get(site,{}).get(resource,0))
				if stock<=0: continue
				var owner: String = humans.factions.territory.owners.get(other,"")
				if not owner.is_empty() and humans.factions.diplomacy.hostile(actor.faction,owner): continue
				var rank: float = float(x*x+y*y)*4.0+float(world.changed[other].size())*2.0-minf(float(stock),5.0)*0.3
				if rank>=score: continue
				# Use the real facade position, not an arbitrary loot teleport.
				for building in world.generate(other).buildings:
					if building.id!=site: continue
					var at: Vector2 = Supplies.entrance(building)
					if Grid.cell_at(at)!=other: continue
					if next_cell(world,cell,other)==cell: continue
					best = site
					goal = at
					score = rank
					break
	if best.is_empty(): return {}
	assign(actor,best,resource,goal)
	return actor.supply_mission

static func next_cell(world,start: Vector2i,finish: Vector2i) -> Vector2i:
	if start==finish: return start
	var queue: Array[Vector2i] = [start]
	var first: Dictionary = {start:start}
	var cursor: int = 0
	while cursor<queue.size() and cursor<MAX_SEARCH:
		var here: Vector2i = queue[cursor]
		cursor += 1
		for direction in DIRECTIONS:
			var there: Vector2i = here+direction
			if first.has(there) or absi(there.x-start.x)>RADIUS or absi(there.y-start.y)>RADIUS: continue
			if world.active.has(there) or not world.changed.has(there): continue
			first[there] = there if here==start else first[here]
			if there==finish: return first[there]
			queue.append(there)
	return start

## Data-only movement. Cannot cross an unloaded/uninitialized route or
## materialize another copy; caller owns transfer between sector dictionaries.
static func advance_remote(world,actor: Dictionary,cell: Vector2i,mission: Dictionary,dt: float) -> Vector2i:
	var target_cell: Vector2i = Grid.cell_at(mission.goal)
	var next: Vector2i = next_cell(world,cell,target_cell)
	if next==cell and target_cell!=cell: return cell
	var goal: Vector2 = mission.goal if target_cell==cell else (Vector2(next)+Vector2(0.5,0.5))*Grid.CHUNK_SIZE
	actor.goal = mission.goal
	actor.task = "scavenge"
	var previous: Vector2 = actor.position
	actor.position = previous.move_toward(goal,1.65*dt)
	if previous.distance_squared_to(actor.position)>0.0001: actor.facing = previous.direction_to(actor.position)
	return Grid.cell_at(actor.position)
