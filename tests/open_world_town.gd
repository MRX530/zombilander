extends SceneTree
const World = preload("res://scripts/open_world/chunk_world.gd")
const Pilot = preload("res://scripts/open_world/generation/pilot_town.gd")
const Grid = preload("res://scripts/open_world/core/chunk_coordinates.gd")
const Roads = preload("res://scripts/open_world/generation/road_network.gd")
const Layout = preload("res://scripts/open_world/generation/settlement_layout.gd")
const Catalog = preload("res://scripts/open_world/generation/settlement_catalog.gd")
const Presenter = preload("res://scripts/open_world/terrain/chunk_presenter.gd")
const Session = preload("res://scripts/open_world/persistence/session_snapshot.gd")
const Human = preload("res://scripts/open_world/survivors/survivor_population.gd")
const Simulation = preload("res://scripts/open_world/simulation/global_simulation.gd")
const Survival = preload("res://scripts/open_world/survival/player_survival.gd")
const TownDressing = preload("res://scripts/open_world/terrain/town_dressing.gd")
const YardDressing = preload("res://scripts/open_world/terrain/yard_dressing.gd")
const Height = preload("res://scripts/open_world/terrain/height_field.gd")
const SPEC = preload("res://resources/open_world/scale_v3.tres")
var failures := 0
var checks := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool,description: String) -> void:
	checks += 1
	if ok: return
	failures += 1
	push_error("FAIL: "+description)

func run() -> void:
	for seed_value in [1,194,999]:
		var world := World.new(seed_value,2,64,World.Profile.TOWN_ID)
		var same := World.new(seed_value,2,64,World.Profile.TOWN_ID)
		var roads := Roads.new(seed_value)
		var catalog := Catalog.new(seed_value,Layout.new(seed_value,world.profile))
		var seen: Dictionary = {}
		var lots: Array[Rect2] = []
		var landmarks: Dictionary = {"church":0,"park":0,"shop":0,"house":0}
		var safe := true
		var linked := true
		var stable := true
		var elapsed := 0
		for x in range(Pilot.AREA.position.x,Pilot.AREA.end.x):
			for y in range(Pilot.AREA.position.y,Pilot.AREA.end.y):
				var cell := Vector2i(x,y)
				var start := Time.get_ticks_usec()
				var data: Dictionary = world.generate(cell)
				elapsed += Time.get_ticks_usec()-start
				if data!=same.generate(cell): stable = false
				if not data.plaza.is_empty(): landmarks.park += 1
				for building in data.buildings:
					var size: Vector2 = building.footprint
					var rect := Rect2(building.position-size*0.5,size)
					var bounds := Rect2(Vector2(cell)*Grid.CHUNK_SIZE,Vector2.ONE*Grid.CHUNK_SIZE)
					if not bounds.encloses(rect) or seen.has(building.id): safe = false
					for sibling in lots:
						if rect.intersects(sibling): safe = false
					lots.append(rect)
					var local_size: Vector3 = SPEC.dimensions(building.kind,building.variant)
					var fac: Vector2 = building.facing
					var side := Vector2(fac.y,-fac.x)
					for dx in [-0.5,0.5]:
						for dz in [-0.5,0.5]:
							var p: Vector2 = building.position+side*local_size.x*float(dx)+fac*local_size.z*float(dz)
							if roads.distance_at(p.x,p.y)<4.5: safe = false
					var frontage: Vector2 = building.position+fac*float(building.door_depth)
					var street := roads.centerline(1,0,frontage.x)
					if (street-frontage.y)*fac.y<=0 or data.settlement_membership[building.id]!=Pilot.SITE_ID: linked = false
					landmarks[building.kind] += 1
					seen[building.id] = true
		var village := catalog.describe(Pilot.SITE_ID)
		print("Pilot town seed %d: %s, generation average %.3f ms per sector" % [seed_value,str(landmarks),float(elapsed)/float(Pilot.AREA.get_area())/1000.0])
		check(safe and linked and stable,"stable parcels stay inside their sector, face the road and preserve memberships")
		check(not village.is_empty() and village.name=="Las Palmas" and village.building_ids.size()==seen.size(),"all pilot buildings belong to Las Palmas")
		check(landmarks.church==1 and landmarks.park==1 and landmarks.shop==1 and landmarks.house>=6,"one plaza, church and shop with several houses")
	var world := World.new(194,2,64,World.Profile.TOWN_ID)
	var legacy := World.new(194,2,64)
	var payload := Session.capture(world,Human.new(194,world.profile),Simulation.new(),Survival.new(),Vector2(16,16))
	var staged := Session.stage(payload,2)
	check(not staged.is_empty() and staged.world.profile.layout_id==World.Profile.TOWN_ID,"v3 session persists its explicit layout")
	var old_payload := Session.capture(legacy,Human.new(194,legacy.profile),Simulation.new(),Survival.new(),Vector2(16,16))
	var old_stage := Session.stage(old_payload,2)
	check(not old_stage.is_empty() and old_stage.world.generate(Pilot.CHURCH_CELL)==legacy.generate(Pilot.CHURCH_CELL),"finite_v2 restore preserves its original lot layout")
	var field := Height.new(194)
	var roads := Roads.new(194)
	var total_grass: int = 0
	var total_shrubs: int = 0
	var valid_cover: bool = true
	var stable_cover: bool = true
	for x in range(Pilot.AREA.position.x,Pilot.AREA.end.x):
		for y in range(Pilot.AREA.position.y,Pilot.AREA.end.y):
			var cell := Vector2i(x,y)
			var data: Dictionary = world.generate(cell)
			var cover: Dictionary = TownDressing.cover_layout(cell,data,field,roads,194)
			stable_cover = stable_cover and cover==TownDressing.cover_layout(cell,data,field,roads,194)
			valid_cover = valid_cover and cover.grass.size()<=TownDressing.MAX_GRASS and cover.shrubs.size()<=TownDressing.MAX_SHRUBS
			for group in [cover.grass,cover.shrubs]:
				for record in group:
					var p: Vector2 = record.position
					var distances: Vector2 = roads.distances_at(p.x,p.y)
					var clear_road: bool = minf(distances.x,distances.y)>=4.0 and maxf(distances.x,distances.y)>=8.0 if record.get("roadside",false) else (roads.distance_at(p.x,p.y)>=6.5 or (record.get("corner",false) and minf(distances.x,distances.y)>=4.05 and maxf(distances.x,distances.y)<=5.25))
					valid_cover = valid_cover and clear_road and YardDressing.clear_point(p,cell,data.buildings,[],[],0.8)
					if cell.x==1: valid_cover = valid_cover and absf(p.x-48.0)>=2.1
					if not data.plaza.is_empty():
						var relative: Vector2 = p-data.plaza.position
						if absf(relative.x)<11.6 and absf(relative.y)<8.0:
							valid_cover = valid_cover and absf(relative.y)>=1.85 and absf(relative.y)<=5.7 and absf(relative.x)<=9.4
			total_grass += cover.grass.size()
			total_shrubs += cover.shrubs.size()
	check(stable_cover,"deterministic town cover")
	check(valid_cover,"bounded town cover preserves roads, doors and park paths")
	check(total_grass>0 and total_shrubs>0,"town contains real vegetation records")
	print("TOWN_COVER ",JSON.stringify({"grass":total_grass,"shrubs":total_shrubs}))
	var presenter := Presenter.new()
	root.add_child(presenter)
	presenter.setup(world)
	presenter.sync_at(Vector2(16,16),25)
	var church: Node3D
	for child in presenter.presented[Pilot.CHURCH_CELL].get_children():
		if child.get_meta("building_id","")=="building:1:1:0": church = child
	check(is_instance_valid(church) and church.get_node("SolidVolumes").get_child_count()>=4,"the church streams with physical walls")
	check(presenter.presented[Pilot.PARK_CELL].get_meta("town_solids",[]).size()>=4,"park benches have real collision and navigation bounds")
	var park_cover: Node3D
	for child in presenter.presented[Pilot.PARK_CELL].get_children():
		if child.has_meta("ground_cover"): park_cover = child
	check(is_instance_valid(park_cover) and park_cover.get_child_count()<=7,"park uses bounded real foliage batches")
	var facade_found: bool = false
	for chunk in presenter.presented.values():
		for child in chunk.get_children():
			if child.has_meta("building_id") and is_instance_valid(child.get("world_detail")):
				facade_found = facade_found or bool(child.world_detail.get_meta("weathered_facades",false))
	check(facade_found,"weathered side facade instantiated in the real town")
	presenter.queue_free()
	await process_frame
	print("Pilot town: %d checks, %d failures" % [checks,failures])
	quit(0 if failures==0 else 1)
