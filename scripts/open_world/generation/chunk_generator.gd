extends RefCounted
const Profile = preload("res://scripts/open_world/generation/finite_world.gd")
const Grid = preload("res://scripts/open_world/core/chunk_coordinates.gd")
const BiomeField = preload("res://scripts/open_world/generation/biome_field.gd")
const RoadNetwork = preload("res://scripts/open_world/generation/road_network.gd")
const Pilot = preload("res://scripts/open_world/generation/pilot_town.gd")
const SettlementLayout = preload("res://scripts/open_world/generation/settlement_layout.gd")
const SettlementCatalog = preload("res://scripts/open_world/generation/settlement_catalog.gd")
const CHUNK_SIZE: float = Grid.CHUNK_SIZE
const PropertyParcels = preload("res://scripts/open_world/generation/property_parcels.gd")

static func blocked_spawn(at: Vector2,buildings: Array[Dictionary]) -> bool:
	for building in buildings:
		var size: Vector2 = building.footprint
		var point: Vector2 = building.position
		if Rect2(point-size*0.5,size).grow(0.40).has_point(at): return true
	return false

## Remote seeding only consumes buildings, membership and zombies. Skip visual parcel/access planning until the cell is genuinely streamed.
static func generate(world_seed: int,cell: Vector2i,profile: Profile = null,include_parcels: bool = true,shared_layout: SettlementLayout = null) -> Dictionary:
	if profile!=null and not profile.contains(cell): return {}
	var rng = RandomNumberGenerator.new()
	rng.seed = hash([world_seed,cell.x,cell.y])
	# Consume the legacy draw to preserve existing population IDs and positions.
	rng.randi_range(0,2)
	var center: Vector2 = (Vector2(cell)+Vector2(0.5,0.5))*CHUNK_SIZE
	var region: Dictionary = BiomeField.new(world_seed).describe(center.x,center.y)
	var road_data: Dictionary = RoadNetwork.new(world_seed).describe(cell)
	var road: bool = not road_data.routes.is_empty()
	var zombies: Dictionary = {}
	var count: int = rng.randi_range(0,5) if road else rng.randi_range(0,2)
	var layout: SettlementLayout = shared_layout if shared_layout!=null and shared_layout.world_seed==world_seed and shared_layout.profile==profile else SettlementLayout.new(world_seed,profile)
	var buildings: Array[Dictionary] = layout.describe(cell).duplicate(true)
	var secondary:Array[Dictionary]=layout.secondary_streets(cell)
	if not secondary.is_empty():road_data["secondary_routes"]=secondary
	if profile!=null:
		var zone = profile.zone_at(center)
		var building_risk := 0
		for building in buildings:
			building_risk += 1 if building.kind=="house" else 2
		var cap: int = mini(12,(zone.zombies if road else ceili(zone.zombies*0.5))+mini(4,building_risk))
		count = rng.randi_range(0,cap)
	var sparse: bool = profile!=null and profile.population_revision>=2
	if sparse:
		var zone = profile.zone_at(center)
		var sector := Vector2i(floori(float(cell.x)/3.0),floori(float(cell.y)/3.0))
		var pressure := posmod(hash([world_seed,sector,0x71a3]),100)
		var cell_roll := posmod(hash([world_seed,cell,0x31c2]),100)
		if zone.danger>=3 and pressure<18 and (road or not buildings.is_empty()):
			count = mini(count,3 if zone.danger>=4 else 2)
		elif cell_roll<25+zone.danger*7 and (road or cell_roll<18):
			count = mini(count,1)
		else:
			count = 0
	for i in range(count):
		var id: String = "%d:%d:%d" % [cell.x,cell.y,i]
		var p: Vector2 = Vector2(cell)*CHUNK_SIZE+Vector2(rng.randf_range(2.0,30.0),rng.randf_range(2.0,30.0))
		if sparse and blocked_spawn(p,buildings):
			var origin := Vector2(cell)*CHUNK_SIZE
			var found := false
			for attempt in range(8):
				var angle := float(attempt)*TAU/8.0
				var candidate := (p+Vector2.from_angle(angle)*4.0).clamp(origin+Vector2.ONE*2.0,origin+Vector2.ONE*30.0)
				if blocked_spawn(candidate,buildings): continue
				p = candidate
				found = true
				break
			if not found: continue
		zombies[id] = {"position":p,"target":p,"memory":0.0,"hp":60.0}
	var parcel_plan:Dictionary={}
	if include_parcels and profile!=null and profile.layout_id==Profile.TOWN_ID:
		parcel_plan=PropertyParcels.plan(cell,buildings,secondary,layout.roads)
		var pending:bool=false
		for rec in parcel_plan.values():
			if rec.status=="needs_review" and rec.access.is_empty():pending=true;break
		if pending:
			var neighbors:Array=[]
			var nearby_streets:Array=[]
			for dx in range(-1,2):
				for dz in range(-1,2):
					var member:=cell+Vector2i(dx,dz)
					if member==cell or not profile.contains(member):continue
					neighbors.append_array(layout.describe(member))
					nearby_streets.append_array(layout.secondary_streets(member))
			parcel_plan=PropertyParcels.plan(cell,buildings,secondary,layout.roads,neighbors,nearby_streets)
	var settlements = SettlementCatalog.new(world_seed,layout)
	var town: bool = layout.pilot!=null and Pilot.AREA.has_point(cell)
	var plaza: Dictionary = layout.pilot.public_space(cell) if town else {}
	return {"cell":cell,"biome":region.biome,"region":region,"road":road,"road_data":road_data,"secondary_streets":secondary,"buildings":buildings,"parcel_plan":parcel_plan,"settlement_membership":settlements.memberships(buildings),"town":town,"plaza":plaza,"zombies":zombies}
