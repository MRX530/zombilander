extends SceneTree
const World = preload("res://scripts/open_world/chunk_world.gd")
const Pilot = preload("res://scripts/open_world/generation/pilot_town.gd")
const Town = preload("res://scripts/open_world/terrain/town_dressing.gd")
const Roads = preload("res://scripts/open_world/generation/road_network.gd")
const Presenter = preload("res://scripts/open_world/terrain/chunk_presenter.gd")
const Yard = preload("res://scripts/open_world/terrain/yard_dressing.gd")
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
		var service: int = 0
		for x in range(Pilot.AREA.position.x,Pilot.AREA.end.x):
			for y in range(Pilot.AREA.position.y,Pilot.AREA.end.y):
				var cell := Vector2i(x,y)
				var data: Dictionary = world.generate(cell)
				var records: Array[Dictionary] = Town.street_props(cell,data,roads,seed_value)
				check(records.size()<=5 and records==Town.street_props(cell,data,roads,seed_value),"bounded deterministic fixtures")
				for r in records:
					if r.kind in ["dumpster","barrel","sign"]: service += 1
					for p in [r.rect.position,r.rect.end,Vector2(r.rect.position.x,r.rect.end.y),Vector2(r.rect.end.x,r.rect.position.y)]:
						check(roads.distance_at(p.x,p.y)>=5.96 and Yard.clear_point(p,cell,data.buildings,[],[],0.65),"solid stays outside municipal walkway and door")
		check(service>=3,"town includes municipal service fixtures")
	var presenter := Presenter.new()
	root.add_child(presenter)
	presenter.setup(World.new(194,2,64,World.Profile.TOWN_ID))
	presenter.sync_at(Vector2(16,16),25)
	var curb_count: int = 0
	var apron_count: int = 0
	for chunk in presenter.presented.values():
		var segments: int = chunk.get_meta("municipal_paving_segments",0)
		if segments>0:
			var curb := chunk.get_node_or_null("MunicipalCurb") as MeshInstance3D
			check(segments<=64 and curb!=null and curb.mesh.get_surface_count()==1,"one bounded curb batch per paved sector")
			check(curb.find_children("*","CollisionObject3D",true,false).is_empty(),"curbs are visual only")
			curb_count += 1
		apron_count += int(chunk.get_meta("service_aprons",0))
	check(curb_count>=5 and apron_count>=3,"municipal geometry instantiated in the live world")
	print("SCENE10_URBAN ",JSON.stringify({"checks":checks,"failures":failures,"curb_batches":curb_count,"service_aprons":apron_count}))
	presenter.queue_free()
	await process_frame
	quit(0 if failures==0 else 1)
