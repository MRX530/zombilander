extends SceneTree
const Visibility = preload("res://scripts/open_world/environment/camera_visibility.gd")
var checks: int = 0
var failures: int = 0
func _initialize() -> void: call_deferred("run")
func check(ok: bool,label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+label)
func run() -> void:
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.position = Vector3(13,15.5,13)
	camera.look_at(Vector3.UP*0.5)
	var actor := Vector3.ZERO
	var chunk := Node3D.new()
	root.add_child(chunk)
	var tree := MeshInstance3D.new()
	tree.mesh = BoxMesh.new()
	tree.mesh.size = Vector3(2,6,2)
	tree.position = Vector3(2,3,2)
	tree.set_meta("art_tree",true)
	chunk.add_child(tree)
	var other := MeshInstance3D.new()
	other.mesh = tree.mesh
	other.position = Vector3(-5,3,2)
	other.set_meta("art_tree",true)
	chunk.add_child(other)
	var building := Node3D.new()
	building.set_meta("building_id","test")
	building.position = Vector3(4,0,4)
	chunk.add_child(building)
	var body := StaticBody3D.new()
	building.add_child(body)
	var collider := CollisionShape3D.new()
	collider.shape = BoxShape3D.new()
	collider.shape.size = Vector3(3,10,3)
	collider.position.y = 5.0
	body.add_child(collider)
	var batch := MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = tree.mesh
	mm.instance_count = 2
	var t := Transform3D(Basis.IDENTITY,Vector3(1,3,1))
	var u := Transform3D(Basis.IDENTITY,Vector3(-5,3,1))
	mm.set_instance_transform(0,t)
	mm.set_instance_transform(1,u)
	batch.multimesh = mm
	batch.set_meta("authored_tree_batch",true)
	chunk.add_child(batch)
	var visibility := Visibility.new()
	var chunks := {Vector2i.ZERO:chunk}
	visibility.step(camera,actor,chunks,0.11)
	check(not tree.visible,"blocking tree hidden")
	check(other.visible,"unrelated tree visible")
	check(not building.visible and not collider.disabled,"building cutaway preserves collider")
	if DisplayServer.get_name()!="headless":
		check(mm.get_instance_transform(0).basis.x.length()<0.001,"blocking batch instance cut")
		check(mm.get_instance_transform(1).is_equal_approx(u),"unrelated batch instance unchanged")
	visibility.step(camera,Vector3(-15,0,-15),chunks,0.11)
	check(tree.visible and building.visible,"objects restored")
	if DisplayServer.get_name()!="headless": check(mm.get_instance_transform(0).is_equal_approx(t),"instance transform restored")
	visibility.clear()
	var original: Vector3 = camera.position
	Visibility.follow(camera,Vector3(1,0,0),Vector3(13,15.5,13),0.016)
	check(camera.position.x>original.x and camera.position.x<14.0,"smooth follow")
	Visibility.follow(camera,Vector3(100,0,0),Vector3(13,15.5,13),0.016)
	check(camera.position.is_equal_approx(Vector3(113,15.5,13)),"teleport snaps")
	chunk.free()
	camera.free()
	print("SCENE19_VISIBILITY ",JSON.stringify({"checks":checks,"failures":failures}))
	quit(0 if failures==0 else 1)
