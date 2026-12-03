extends SceneTree
const World = preload("res://scripts/open_world/chunk_world.gd")
const Pilot = preload("res://scripts/open_world/generation/pilot_town.gd")
const Roads = preload("res://scripts/open_world/generation/road_network.gd")
const Wear = preload("res://scripts/open_world/terrain/street_wear.gd")
const Yard = preload("res://scripts/open_world/terrain/yard_dressing.gd")
const Presenter = preload("res://scripts/open_world/terrain/chunk_presenter.gd")
var checks: int = 0
var failures: int = 0
func _initialize() -> void: call_deferred("run")
func check(ok: bool,label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+label)
func run() -> void:
	for seed_value in [1,194,999]:
		var world := World.new(seed_value,2,64,World.Profile.TOWN_ID)
		var roads := Roads.new(seed_value)
		var count: int = 0
		for x in range(Pilot.AREA.position.x,Pilot.AREA.end.x):
			for y in range(Pilot.AREA.position.y,Pilot.AREA.end.y):
				var cell := Vector2i(x,y)
				var data: Dictionary = world.generate(cell)
				var records: Array[Dictionary] = Wear.layout(cell,data,roads,seed_value)
				check(records.size()<=Wear.LIMIT and records==Wear.layout(cell,data,roads,seed_value),"bounded deterministic debris")
				for r in records:
					var p: Vector2 = r.position
					var distance: Vector2 = roads.distances_at(p.x,p.y)
					check(minf(distance.x,distance.y)>=3.75 and maxf(distance.x,distance.y)>=8.0 and Yard.clear_point(p,cell,data.buildings,[],[],0.48),"clear road, crossroads and entrances")
					check(r.size<=0.32 and (cell.x!=1 or absf(p.x-48.0)>=2.0),"small debris outside crossing")
				count += records.size()
		check(count>0,"seed produces street remnants")
		print("STREET_LAYOUT ",seed_value," count=",count)
	var world := World.new(194,2,64,World.Profile.TOWN_ID)
	var presenter := Presenter.new()
	root.add_child(presenter)
	presenter.setup(world)
	presenter.sync_at(Vector2(16,16),25)
	var count: int = 0
	var batches: int = 0
	for chunk in presenter.presented.values():
		var records: Array = chunk.get_meta("street_remnants",[])
		if records.is_empty(): continue
		var node: MeshInstance3D = chunk.get_node("StreetRemnants")
		var expected_vertices: int = records.size()*12
		for record in records:
			if record.kind==2: expected_vertices += 9
		check(node.mesh.get_surface_count()==1 and node.mesh.surface_get_array_len(0)==expected_vertices,"one bounded batch with additional masonry fragments")
		check(node.find_children("*","CollisionObject3D",true,false).is_empty(),"cosmetic only")
		count += records.size()
		batches += 1
	check(count>0 and batches<=25,"actual presented meshes")
	print("STREET_ART ",JSON.stringify({"records":count,"batches":batches,"checks":checks,"failures":failures}))
	presenter.queue_free()
	await process_frame
	quit(0 if failures==0 else 1)
