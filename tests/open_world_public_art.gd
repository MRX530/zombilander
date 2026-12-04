extends SceneTree
const World = preload("res://scripts/open_world/chunk_world.gd")
const Facade = preload("res://scripts/open_world/terrain/architectural_detail.gd")
const Public = preload("res://scripts/open_world/terrain/public_facades.gd")
const Sites = preload("res://scripts/open_world/generation/exploration_sites.gd")
const Architecture = preload("res://scripts/open_world/generation/building_architecture.gd")
const Assembly = preload("res://scripts/open_world/scale/scale_assembly.gd")
const Spec = preload("res://resources/open_world/scale_v3.tres")
const Presenter = preload("res://scripts/open_world/terrain/chunk_presenter.gd")
var checks: int = 0
var failures: int = 0
func _initialize() -> void: call_deferred("run")
func check(ok: bool,label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+label)
func verify(detail: Node3D,data: Dictionary) -> void:
	var identity: String = Public.identity(data)
	check(detail.get_meta("public_identity","")==identity,"identity matches interior profile")
	check(detail.part_count>=20 and detail.part_count<=150,"bounded geometric relief")
	check(detail.find_children("*","CollisionObject3D",true,false).is_empty(),"no new collision bodies in visual facade")
	var expected: String = "IGLESIA" if data.kind=="church" else Sites.profile(data).get("sign","")
	check(detail.get_meta("landmark_sign","")==expected,"sign matches actual site")
	var p: Dictionary = Architecture.describe(data)
	var clear := AABB(Vector3(-p.door.x*0.5+0.08,0.12,p.depth*0.5-0.025),Vector3(p.door.x-0.16,p.door.y-0.24,0.95))
	var unobstructed: bool = true
	var batches: int = 0
	for child in detail.get_children():
		if not child is MultiMeshInstance3D: continue
		batches += 1
		for i in range(child.multimesh.instance_count):
			var bounds: AABB = child.multimesh.get_instance_transform(i)*AABB(-Vector3.ONE*0.5,Vector3.ONE)
			if clear.intersects(bounds): unobstructed = false
	check(unobstructed,"door clearance preserved "+identity)
	check(batches<=12,"bounded material batches")
	print("PUBLIC_ART ",identity," ",data.id," parts=",detail.part_count," batches=",batches)
func run() -> void:
	var world := World.new(194,2,64,World.Profile.TOWN_ID)
	var samples: Dictionary = {}
	for x in range(-32,32):
		for y in range(-32,32):
			for data in world.generate(Vector2i(x,y)).buildings:
				var id: String = Public.identity(data)
				if data.kind!="house" and not id.is_empty() and not samples.has(id): samples[id] = data
			if samples.size()>=6: break
		if samples.size()>=6: break
	for id in ["grocer","pharmacy","workshop","distribution","first_aid","church"]:
		check(samples.has(id),"generated representative "+id)
		if not samples.has(id): continue
		var detail := Facade.new()
		root.add_child(detail)
		detail.setup(samples[id],true)
		verify(detail,samples[id])
		detail.free()
	var presenter := Presenter.new()
	root.add_child(presenter)
	presenter.setup(world)
	presenter.sync_at(Vector2(16,16),25)
	var seen: Dictionary = {}
	for cell in presenter.presented:
		for data in world.active[cell].buildings:
			if data.kind not in ["shop","church"]: continue
			for node in presenter.presented[cell].get_children():
				if node.get_meta("building_id","")!=data.id: continue
				check(is_instance_valid(node.world_detail),"public detail instantiated in live town")
				if is_instance_valid(node.world_detail): verify(node.world_detail,data)
				if data.kind=="church":
					var roofs: int = 0
					for child in node.get_children():
						if child.get_meta("public_roof",false): roofs += 1
					check(roofs==2,"church uses two authored corrugated roofs")
					var original := Assembly.new()
					root.add_child(original)
					original.setup(Spec,"church",data.variant)
					check(node.body_solid_count==original.body_solid_count+1,"church collision count unchanged")
					var same: bool = true
					for i in range(original.collision.get_child_count()):
						var a: CollisionShape3D = original.collision.get_child(i)
						var b: CollisionShape3D = node.collision.get_child(i)
						same = same and a.position==b.position and a.shape.size==b.shape.size
					check(same,"all original church collision sizes and positions retained")
					original.free()
				seen[data.kind] = true
	check(seen.has("shop") and seen.has("church"),"both public sites constructed")
	presenter.queue_free()
	await process_frame
	print("Public architecture: ",checks," checks, ",failures," failures")
	quit(0 if failures==0 else 1)
