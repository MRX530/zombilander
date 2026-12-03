extends SceneTree
const Roadside = preload("res://scripts/open_world/terrain/roadside_visual.gd")
const Vehicles = preload("res://scripts/open_world/terrain/vehicle_mesh.gd")
const Room = preload("res://scripts/open_world/survival/interior_room.gd")
const Architecture = preload("res://scripts/open_world/generation/building_architecture.gd")
const Wildlife = preload("res://scripts/open_world/wildlife/wildlife.gd")
var checks: int = 0
var failures: int = 0
func _initialize() -> void: call_deferred("run")
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+label)
func run() -> void:
	for kind in Vehicles.SIZES:
		for variant in range(4):
			var car := Roadside.new()
			root.add_child(car)
			var dims: Vector3 = Vehicles.SIZES[kind]
			car.make_vehicle(kind,dims,variant,true)
			check(car.get_meta("vehicle_mesh_revision",0)==16,"new revision")
			check(car.get_meta("vehicle_source","")== (Roadside.ALTERNATES[kind] if variant%2==1 else "apocalypse/"+kind),"deterministic asset selection")
			var bounds := AABB()
			var found: bool = false
			for part in car.render_parts:
				if car.near_details.has(part): continue
				var b: AABB = car.global_transform.affine_inverse()*part.global_transform*part.get_aabb()
				bounds = bounds.merge(b) if found else b
				found = true
			check(found and bounds.size.is_equal_approx(dims) and absf(bounds.position.y)<0.001,"grounded collider envelope")
			car.set_detail(2)
			for part in car.render_parts:
				check(part.visible != car.near_details.has(part),"far body remains visible and debris culled")
			car.free()
	var profile: Dictionary = Architecture.describe({"id":"scene16","kind":"house","footprint":Vector2(7,8),"height":6.0,"facing":Vector2.DOWN,"variant":0})
	for level in [0,1]:
		var room := Room.new()
		root.add_child(room)
		room.setup_architecture(Vector3.ZERO,"house","scene16",194,level,profile,false)
		for id in ["window_left","window_right"]:
			var fixture: Dictionary = room.fixture_nodes[id]
			for state in ["closed","open","barred","broken","closed"]:
				room.set_fixture(id,state)
				check(fixture.state==state,"fixture state preserved")
				check(not fixture.cutaway.visible and not fixture.leaf.is_visible_in_tree() and not fixture.bar.is_visible_in_tree() and not fixture.recess.is_visible_in_tree(),"front windows cannot occlude actor")
				for piece in fixture.glass: check(piece.is_visible_in_tree()==(state=="broken"),"ground shards retain state")
		room.free()
	check(not Wildlife.SPECIES.has("pig"),"no stylized pig generation")
	print("SCENE16 ",JSON.stringify({"checks":checks,"failures":failures}))
	quit(0 if failures==0 else 1)
