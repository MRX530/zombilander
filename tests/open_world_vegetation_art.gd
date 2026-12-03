extends SceneTree
const World = preload("res://scripts/open_world/chunk_world.gd")
const Pilot = preload("res://scripts/open_world/generation/pilot_town.gd")
const Roads = preload("res://scripts/open_world/generation/road_network.gd")
const Town = preload("res://scripts/open_world/terrain/town_dressing.gd")
const Art = preload("res://scripts/open_world/terrain/vegetation_art.gd")
const Yard = preload("res://scripts/open_world/terrain/yard_dressing.gd")
const Presenter = preload("res://scripts/open_world/terrain/chunk_presenter.gd")
const Zombies = preload("res://scripts/open_world/population/zombie_presenter.gd")
var checks: int = 0
var failures: int = 0
func _initialize() -> void: call_deferred("run")
func check(ok: bool,label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+label)
func run() -> void:
	for kind in ["grass","shrub","tree","tree_alt"]:
		var mesh: ArrayMesh = Art.mesh_for(kind)
		var bounds: AABB = mesh.get_aabb()
		var triangles: int = mesh.surface_get_array_len(0)/3
		check(mesh==Art.mesh_for(kind) and triangles>=70 and triangles<=1200,"bounded reusable original mesh "+kind)
		check(bounds.size.x>0.5 and bounds.size.z>0.5 and bounds.size.y>0.45,"volumetric shape "+kind)
		print("BOTANICAL_MESH ",kind," triangles=",triangles," bounds=",bounds)
	for seed_value in [1,194,999]:
		var world := World.new(seed_value,2,64,World.Profile.TOWN_ID)
		var roads := Roads.new(seed_value)
		var count: int = 0
		var prop_counts: Dictionary = {}
		for x in range(Pilot.AREA.position.x,Pilot.AREA.end.x):
			for y in range(Pilot.AREA.position.y,Pilot.AREA.end.y):
				var cell := Vector2i(x,y)
				var data: Dictionary = world.generate(cell)
				var records: Array[Dictionary] = Town.tree_layout(cell,data,roads,seed_value)
				check(records==Town.tree_layout(cell,data,roads,seed_value) and records.size()<=6,"deterministic bounded trees")
				var props: Array[Dictionary] = Town.street_props(cell,data,roads,seed_value)
				check(props==Town.street_props(cell,data,roads,seed_value) and props.size()<=5,"deterministic bounded street composition")
				for prop in props:
					prop_counts[prop.kind] = int(prop_counts.get(prop.kind,0))+1
					check(prop.solid and roads.distance_at(prop.position.x,prop.position.y)>=4.3,"solid street prop outside lane")
				for r in records:
					var p: Vector2 = r.position
					check(roads.distance_at(p.x,p.y)>=6.5 and Yard.clear_point(p,cell,data.buildings,[],[],2.1),"tree preserves road and doors")
					count += 1
		check(count>=30,"substantial town canopy")
		print("TOWN_TREES ",seed_value," count=",count," props=",prop_counts)
		check(prop_counts.get("pickup",0)+prop_counts.get("sports",0)>0 and prop_counts.has("pole") and prop_counts.has("fence"),"recognizable street assets in town")
	var world := World.new(194,2,64,World.Profile.TOWN_ID)
	var presenter := Presenter.new()
	root.add_child(presenter)
	presenter.setup(world)
	presenter.sync_at(Vector2(16,16),25)
	var zombies := Zombies.new()
	root.add_child(zombies)
	zombies.setup(world,presenter)
	zombies.update_obstacles()
	var count: int = 0
	var props_count: int = 0
	for chunk in presenter.presented.values():
		if not chunk.has_meta("art_trees"): continue
		for prop in chunk.get_meta("roadside_props",[]):
			check(zombies.routes.blocked_point(prop.position),"street prop registered in navigation")
			props_count += 1
		for r in chunk.get_meta("art_trees",[]):
			check(zombies.routes.blocked_point(r.position),"tree trunk recognized by navigation")
			count += 1
	check(count>0,"live town contains new trees")
	print("VEGETATION_ART ",JSON.stringify({"trees":count,"props":props_count,"checks":checks,"failures":failures}))
	zombies.queue_free()
	presenter.queue_free()
	await process_frame
	quit(0 if failures==0 else 1)
