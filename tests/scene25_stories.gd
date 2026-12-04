extends SceneTree
const Stories = preload("res://scripts/open_world/terrain/evacuation_stories.gd")
const World = preload("res://scripts/open_world/chunk_world.gd")
const Presenter = preload("res://scripts/open_world/terrain/chunk_presenter.gd")
const Zombies = preload("res://scripts/open_world/population/zombie_presenter.gd")
const History = preload("res://scripts/open_world/generation/site_history.gd")
var checks: int = 0
var failures: int = 0
func _initialize() -> void: call_deferred("run")
func check(ok: bool,label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+label)
func run() -> void:
	var presenter := Presenter.new()
	root.add_child(presenter)
	var world := World.new(194,2,64,World.Profile.TOWN_ID)
	presenter.setup(world)
	presenter.sync_at(Vector2(16,16),25)
	var zombies := Zombies.new()
	root.add_child(zombies)
	zombies.setup(world,presenter)
	zombies.update_obstacles()
	var counts: Dictionary = {}
	for cell in presenter.presented:
		var chunk: Node3D = presenter.presented[cell]
		var records: Array = chunk.get_meta("scene25_stories",[])
		check(records.size()<=Stories.LIMIT,"bounded stories per sector")
		var data: Dictionary = world.active[cell]
		for r in records:
			counts[r.kind] = int(counts.get(r.kind,0))+1
			check(Stories.safe(r.rect,cell,data,presenter.roads,chunk.get_meta("art_trees",[]),chunk.get_meta("roadside_props",[]),[]),"clear roads, doors, trees and vehicles")
			var found: bool = r.site=="vehicle" and r.kind=="evacuation"
			for lot in data.buildings:
				if lot.id!=r.site: continue
				found = {"ransacked":"ransacked","evacuated":"evacuation","abandoned":"camp"}.get(History.describe(world.world_seed,lot.id,lot.kind),"")==r.kind
			check(found,"story agrees with actual site history")
			var rect: Rect2 = r.rect
			var matches: int = 0
			for solid in chunk.get_meta("town_solids",[]):
				if rect.encloses(solid) and solid.get_center().is_equal_approx(rect.get_center()): matches+=1
			check(matches==1 and zombies.routes.blocked_point(rect.get_center()),"physical and navigation envelope registered")
			for other in records:
				if other==r: continue
				check(not rect.grow(0.65).intersects(other.rect),"story clusters separated")
	check(counts.size()>=2,"multiple narrative types present")
	print("SCENE25 ",JSON.stringify({"checks":checks,"failures":failures,"counts":counts,"chunks":presenter.presented.size()}))
	zombies.queue_free()
	presenter.queue_free()
	await process_frame
	quit(0 if failures==0 else 1)
