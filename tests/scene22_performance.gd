extends SceneTree
const Visibility = preload("res://scripts/open_world/environment/camera_visibility.gd")
const Presenter = preload("res://scripts/open_world/terrain/chunk_presenter.gd")
const World = preload("res://scripts/open_world/chunk_world.gd")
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
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.position = Vector3(13,15.5,13)
	cam.look_at(Vector3.UP*0.5)
	var chunk := Node3D.new()
	root.add_child(chunk)
	var box := BoxMesh.new()
	box.size = Vector3(2,6,2)
	var batch := MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = box
	mm.instance_count = 256
	var source: Array[Transform3D] = []
	for i in range(256):
		var pos := Vector3(2,3,2) if i==0 else Vector3(-30-float(i%16)*3,3,40+float(i/16)*3)
		var t := Transform3D(Basis.IDENTITY,pos)
		source.append(t)
		mm.set_instance_transform(i,t)
	batch.multimesh = mm
	batch.set_meta("authored_tree_batch",true)
	batch.set_meta("camera_tree_transforms",source)
	chunk.add_child(batch)
	var view := Visibility.new()
	var chunks := {Vector2i.ZERO:chunk}
	view.step(cam,Vector3.ZERO,chunks,1.0)
	check(view.instances.has(batch) and view.instances[batch].has(0),"authored tree occludes even headless")
	check(view.instance_tests==1 and view.readbacks==0,"only intersecting instance tested; no readback")
	var writes: int = view.writes
	var start: int = Time.get_ticks_usec()
	for i in range(200): view.step(cam,Vector3.ZERO,chunks,0.11)
	var stationary_us: float = (Time.get_ticks_usec()-start)/200.0
	check(view.scans==1 and view.skipped==200 and view.writes==writes,"stationary camera avoids scans and transform writes")
	start = Time.get_ticks_usec()
	for i in range(200):
		view.clear()
		view.step(cam,Vector3.ZERO,chunks,0.11)
	var forced_us: float = (Time.get_ticks_usec()-start)/200.0
	check(view.scans==201,"forced scans benchmark")
	chunk.set_meta("camera_lod_revision",1)
	view.step(cam,Vector3.ZERO,chunks,0.11)
	check(view.scans==202,"LOD change invalidates stationary cache")
	view.step(cam,Vector3(-15,0,-15),chunks,0.11)
	check(view.instances.is_empty(),"movement restores blocker")
	if DisplayServer.get_name()!="headless": check(mm.get_instance_transform(0).is_equal_approx(source[0]),"restored original transform")
	view.step(cam,Vector3.ZERO,chunks,0.11)
	view.step(cam,Vector3.ZERO,{},0.11)
	check(view.instances.is_empty(),"unloaded chunk restored")
	if DisplayServer.get_name()!="headless": check(mm.get_instance_transform(0).is_equal_approx(source[0]),"detached batch restored")
	print("SCENE22_CAMERA ",JSON.stringify({"stationary_us":stationary_us,"forced_rescan_us":forced_us,"skipped":view.skipped,"readbacks":view.readbacks,"instances_per_batch":256}))
	chunk.free()
	cam.free()
	# Compare the optimized spatial selection with the original exhaustive rule.
	var world := World.new(194,2)
	var terrain := Presenter.new()
	root.add_child(terrain)
	terrain.setup(world)
	var focus := Vector2(16,16)
	world.stream(focus,25)
	for cell in world.active:
		var node := Node3D.new()
		terrain.add_child(node)
		terrain.presented[cell] = node
		world.active[cell].zombies.clear()
		var at := Vector2(cell)*32.0+Vector2(16,16)
		world.active[cell].zombies[str(cell)] = {"position":at,"hp":60.0,"facing":Vector2.DOWN}
	var zombies := Zombies.new()
	root.add_child(zombies)
	zombies.setup(world,terrain)
	var attacks: Array[String] = []
	for i in range(4): zombies.sync_visuals(focus,0.016,attacks)
	var expected: Dictionary = {}
	for cell in world.active:
		for id in world.active[cell].zombies:
			if world.active[cell].zombies[id].position.distance_to(focus)<=zombies.visual_radius: expected[id] = true
	check(zombies.actors.size()==expected.size(),"spatial selection preserves visible actor count")
	for id in expected: check(zombies.actors.has(id),"expected actor present")
	check(zombies.candidate_cells<world.active.size(),"distant cells skipped")
	print("SCENE22_POPULATION ",JSON.stringify({"active_cells":world.active.size(),"candidate_cells":zombies.candidate_cells,"candidate_actors":zombies.candidate_actors,"visible_actors":zombies.actors.size()}))
	zombies.free()
	terrain.free()
	print("SCENE22 ",JSON.stringify({"checks":checks,"failures":failures}))
	quit(0 if failures==0 else 1)
