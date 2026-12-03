extends SceneTree
const Interior = preload("res://scripts/open_world/survival/interior_room.gd")
const Furniture = preload("res://scripts/open_world/survival/interior_furniture.gd")
const State = preload("res://scripts/open_world/survival/interior_state.gd")
var failures: int = 0
func check(ok: bool,label: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: "+label)
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	if OS.get_environment("REQUIRE_FURNITURE_ASSETS")=="1":
		check(Furniture.complete(),"all twenty original furniture models imported")
	for kind in ["house","shop","pharmacy","hardware","warehouse","clinic"]:
		var room = Interior.new()
		root.add_child(room)
		room.setup(Vector3(0,60,0),kind)
		check(room.containers.size()==3 and room.room_kind==kind,"three preserved slots "+kind)
		if OS.get_environment("REQUIRE_FURNITURE_ASSETS")=="1":
			check(room.authored_count>=3,"authored furniture "+kind)
		for entry in room.containers:
			check(State.SLOTS.has(entry.slot),"stable saved slot")
			check(entry.label.get_parent().get_child(0) is StaticBody3D,"original collision retained")
		room.highlight(room.containers[0])
		check(room.containers[0].label.visible and not room.containers[1].label.visible,"only nearby label visible")
		room.highlight({})
		check(not room.containers[0].label.visible,"hide distant label")
		room.set_door("open")
		await physics_frame
		check(room.door_shape.disabled,"door still opens")
		room.free()
	print("Interior visuals: %d failures"%failures)
	quit(0 if failures==0 else 1)
