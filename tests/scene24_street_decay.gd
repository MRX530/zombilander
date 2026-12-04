extends SceneTree
const Decay = preload("res://scripts/open_world/terrain/street_decay.gd")
const Roads = preload("res://scripts/open_world/generation/road_network.gd")
const World = preload("res://scripts/open_world/chunk_world.gd")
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
		var roads := Roads.new(seed_value)
		var total: int = 0
		for x in range(-2,3):
			for y in range(-2,3):
				var cell := Vector2i(x,y)
				var records := Decay.layout(cell,roads,seed_value)
				check(records==Decay.layout(cell,roads,seed_value) and records.size()<=Decay.LIMIT,"seeded bounded layout")
				for r in records:
					total += 1
					check(r.outline.size()==Decay.SIDES,"bounded polygon")
					for offset in r.outline:
						var p: Vector2 = r.position+offset
						var d: Vector2 = roads.distances_at(p.x,p.y)
						check(minf(d.x,d.y)>0.5 and minf(d.x,d.y)<4.15 and maxf(d.x,d.y)>6.9,"damage avoids center lines and crossing")
						check(cell.x!=1 or absf(p.x-48.0)>=2.15,"pedestrian crossing clear")
		check(total>0,"seed produces distress")
	var presenter := Presenter.new()
	root.add_child(presenter)
	presenter.setup(World.new(194,2,64,World.Profile.TOWN_ID))
	presenter.sync_at(Vector2(16,16),25)
	var count: int = 0
	var batches: int = 0
	for chunk in presenter.presented.values():
		var records: Array = chunk.get_meta("scene24_decay",[])
		if records.is_empty(): continue
		var node: MeshInstance3D = chunk.get_node("LocalizedStreetDecay")
		check(node.mesh.get_surface_count()==1 and node.mesh.surface_get_array_len(0)==records.size()*Decay.SIDES*3,"one mesh batch per chunk")
		check(node.find_children("*","CollisionObject3D",true,false).is_empty(),"cosmetic only")
		count += records.size()
		batches += 1
	check(count>0 and batches<=25,"live street geometry")
	print("SCENE24 ",JSON.stringify({"checks":checks,"failures":failures,"records":count,"batches":batches}))
	presenter.queue_free()
	await process_frame
	quit(0 if failures==0 else 1)
