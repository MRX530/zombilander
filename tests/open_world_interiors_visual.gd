extends SceneTree
const Interior = preload("res://scripts/open_world/survival/interior_room.gd")
const Furniture = preload("res://scripts/open_world/survival/interior_furniture.gd")
const State = preload("res://scripts/open_world/survival/interior_state.gd")
const Variation = preload("res://scripts/open_world/survival/interior_variation.gd")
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
	var plans: Dictionary = {}
	for i in range(100):
		var site: String = "building_%d"%i
		var v: Dictionary = Variation.describe(194,site)
		check(v==Variation.describe(194,site),"stable identity "+site)
		plans[v.plan] = true
	check(plans.size()==4,"four identity-derived plans available")
	for kind in ["house","shop","pharmacy","hardware","warehouse","clinic"]:
		var baseline: Dictionary = {}
		for plan in range(Variation.PLAN_COUNT):
			var room = Interior.new()
			root.add_child(room)
			room.setup(Vector3(0,60,0),kind,"test_"+kind,194,plan)
			check(room.containers.size()==3 and room.room_kind==kind,"three preserved slots "+kind)
			check(room.zones.size()>=2,"distinct room zones "+kind)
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
			await physics_frame
			check_access(room)
			var signature: Dictionary = {}
			for entry in room.containers: signature[entry.slot] = {"position":entry.at,"items":entry.items}
			if plan==0: baseline = signature
			elif plan==1:
				for slot in baseline:
					check(signature[slot].position==Variation.point(baseline[slot].position,1),"mirrored slot "+slot)
			for slot in baseline: check(signature.has(slot) and signature[slot].items==baseline[slot].items,"preserved loot identity "+slot)
			room.free()
	print("Interior visuals: %d failures"%failures)
	quit(0 if failures==0 else 1)

## Flood-fill the actual collision footprints with the player's 0.31m capsule
## plus a small safety margin. Test accessible container faces, not centres.
func reachable(room: Node3D) -> Dictionary:
	var seen: Dictionary = {}
	var queue: Array[Vector2i] = [Vector2i(0,6)]
	var step: float = 0.25
	var radius: float = 0.34
	var index: int = 0
	while index<queue.size():
		var cell: Vector2i = queue[index]
		index += 1
		if seen.has(cell): continue
		seen[cell] = false
		var p: Vector2 = Vector2(cell)*step
		if absf(p.x)>room.room_width*0.5-radius or absf(p.y)>4.0-radius: continue
		var blocked: bool = false
		for rect in room.solid_footprints:
			if rect.grow(radius).has_point(p):
				blocked = true
				break
		if blocked: continue
		seen[cell] = true
		for offset in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			if not seen.has(cell+offset): queue.append(cell+offset)
	return seen

func check_access(room: Node3D) -> void:
	var cells: Dictionary = reachable(room)
	for entry in room.containers:
		var accessible: bool = false
		for cell in cells:
			if not cells[cell]: continue
			var p: Vector2 = Vector2(cell)*0.25
			var center = Vector2(entry.at.x,entry.at.z)
			if p.distance_to(center)>2.6: continue
			var nearest: Dictionary = room.nearest(room.to_global(Vector3(p.x,0,p.y)))
			if nearest.get("slot","")==entry.slot:
				accessible = true
				break
		check(accessible,"reachable "+room.room_kind+"/"+entry.slot+"/plan "+str(room.variation.plan))
	for region in room.zones:
		var accessible: bool = false
		for cell in cells:
			if cells[cell] and region.rect.has_point(Vector2(cell)*0.25):
				accessible = true
				break
		check(accessible,"walkable room "+room.room_kind+"/"+region.title+"/plan "+str(room.variation.plan))
