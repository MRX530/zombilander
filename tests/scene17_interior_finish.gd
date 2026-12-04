extends SceneTree
const Room = preload("res://scripts/open_world/survival/interior_room.gd")
const Architecture = preload("res://scripts/open_world/generation/building_architecture.gd")
const Routes = preload("res://scripts/open_world/survival/interior_routes.gd")
const Finish = preload("res://scripts/open_world/survival/interior_finish.gd")
var checks: int = 0
var failures: int = 0
func _initialize() -> void: call_deferred("run")
func check(ok: bool,label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+label)
func run() -> void:
	var added: int = 0
	for size in [Vector2(5,6),Vector2(6,7),Vector2(7,8),Vector2(9,10)]:
		for facing in [Vector2.DOWN,Vector2.RIGHT]:
			var profile = Architecture.describe({"id":"scene17","kind":"house","footprint":size,"height":3.6,"facing":facing,"variant":0})
			var room := Room.new()
			root.add_child(room)
			room.setup_architecture(Vector3.ZERO,"house","scene17",194,0,profile,true)
			check(room.get_meta("scene17_dressed",false),"residential dressing applied")
			check(room.containers.size()==3,"unchanged loot slots")
			check(room.get_node_or_null("WornLivingRug")!=null,"woven rug")
			var routes := Routes.new()
			routes.update(room)
			check(routes.free_point(room.entry_point()),"entry free")
			check(room.stair_landing.is_finite() and routes.free_point(room.stair_landing),"stair landing free")
			for child in room.get_children():
				if not child.has_meta("scene17_furniture"): continue
				added += 1
				check(child.get_child(0) is StaticBody3D,"extra furniture has physical collision")
				check(child.mesh==null,"authored geometry used")
			for id in ["window_left","window_right"]:
				check(not room.fixture_nodes[id].cutaway.visible,"front windows still cut away")
			room.free()
	check(added>0,"additional furniture in suitable layouts")
	print("SCENE17_FINISH ",JSON.stringify({"checks":checks,"failures":failures,"extra_furniture":added}))
	quit(0 if failures==0 else 1)
