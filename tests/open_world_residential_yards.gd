extends SceneTree
const World = preload("res://scripts/open_world/chunk_world.gd")
const Pilot = preload("res://scripts/open_world/generation/pilot_town.gd")
const Roads = preload("res://scripts/open_world/generation/road_network.gd")
const Yards = preload("res://scripts/open_world/terrain/residential_yards.gd")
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
	for seed_value in [1,194,999]:
		var world := World.new(seed_value,2,64,World.Profile.TOWN_ID)
		var roads := Roads.new(seed_value)
		var counts: Dictionary = {}
		var histories: Dictionary = {}
		for x in range(Pilot.AREA.position.x,Pilot.AREA.end.x):
			for y in range(Pilot.AREA.position.y,Pilot.AREA.end.y):
				var cell := Vector2i(x,y)
				var data: Dictionary = world.generate(cell)
				var records: Array[Dictionary] = Yards.layout(cell,data,roads,seed_value)
				check(records==Yards.layout(cell,data,roads,seed_value) and records.size()<=Yards.LIMIT,"bounded deterministic yards")
				var prior: Array[Dictionary] = []
				for record in records:
					check(Yards.safe(record.rect,cell,data.buildings,roads,prior),"fixture preserves lots, entrance and walking clearance")
					prior.append(record)
					counts[record.kind] = int(counts.get(record.kind,0))+1
					histories[record.history] = int(histories.get(record.history,0))+1
		check(counts.size()==4 and histories.size()>=3,"multiple domestic types and histories")
		print("YARD_LAYOUT ",seed_value," ",JSON.stringify(counts)," ",JSON.stringify(histories))
	var world := World.new(194,2,64,World.Profile.TOWN_ID)
	var presenter := Presenter.new()
	root.add_child(presenter)
	presenter.setup(world)
	presenter.sync_at(Vector2(16,16),25)
	var zombies := Zombies.new()
	root.add_child(zombies)
	zombies.setup(world,presenter)
	zombies.update_obstacles()
	var fixtures: int = 0
	var batches: int = 0
	for chunk in presenter.presented.values():
		var records: Array = chunk.get_meta("residential_yards",[])
		if records.is_empty(): continue
		var count: int = 0
		for child in chunk.get_children():
			if not child.has_meta("yard_solid"): continue
			count += 1
			check(child.get_child_count()==1 and child.get_child(0) is CollisionShape3D,"yard physical collision")
		check(count==records.size(),"one collider per fixture")
		for record in records:
			check(chunk.get_meta("town_solids",[]).has(record.rect) and zombies.routes.blocked_point(record.rect.get_center()),"NPC routing sees solid yard fixture")
		fixtures += count
		var visual: Node3D = chunk.get_node("DomesticYards")
		check(visual.get_child_count()<=3,"bounded batches per cell")
		batches += visual.get_child_count()
	check(fixtures>0,"visible domestic yards built")
	print("YARD_ART ",JSON.stringify({"fixtures":fixtures,"batches":batches,"checks":checks,"failures":failures}))
	zombies.queue_free()
	presenter.queue_free()
	await process_frame
	quit(0 if failures==0 else 1)
