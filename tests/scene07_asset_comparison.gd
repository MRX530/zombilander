extends SceneTree
## Comparison in the existing game world, not a concept image.
const Visual = preload("res://scripts/character_visual.gd")
const Vehicles = preload("res://scripts/open_world/terrain/vehicle_mesh.gd")
var output: String = ""
var failures: int = 0
var checks: int = 0
func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="): output = arg.trim_prefix("--output=")
	call_deferred("run")
func check(ok: bool,label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+label)
func shot(label: String) -> void:
	if output.is_empty() or DisplayServer.get_name()=="headless": return
	for i in range(2): await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	check(img!=null and not img.is_empty() and img.save_png(output.path_join(label+".png"))==OK,"capture "+label)
func fit(node: Node3D,height: float) -> AABB:
	var bounds := AABB()
	var found: bool = false
	for part in node.find_children("*","MeshInstance3D",true,false):
		if part.mesh==null or not part.visible: continue
		var box: AABB = node.global_transform.affine_inverse()*part.global_transform*part.get_aabb()
		bounds = bounds.merge(box) if found else box
		found = true
	if found and bounds.size.y>0.01:
		var factor: float = height/bounds.size.y
		node.scale *= factor
		node.position -= Vector3(bounds.get_center().x,bounds.position.y,bounds.get_center().z)*factor
	return bounds
func sample(node: Node3D,label: String) -> void:
	var players: Array[Node] = node.find_children("*","AnimationPlayer",true,false)
	var bones: Array[Node] = node.find_children("*","Skeleton3D",true,false)
	check(not players.is_empty() and not bones.is_empty(),label+" rig and animation player")
	if players.is_empty() or bones.is_empty(): return
	var anim: AnimationPlayer = players[0]
	var rig: Skeleton3D = bones[0]
	for term in ["idle","walk","run","slash","thrust","hit"]:
		var found: StringName = &""
		for clip in anim.get_animation_list():
			if str(clip).to_lower().contains(term):
				found = clip
				break
		check(found!=&"",label+" "+term+" available")
		if found==&"": continue
		anim.play(found)
		anim.advance(0.0)
		anim.seek(anim.current_animation_length*0.40,true)
		rig.force_update_all_bone_transforms()
		var valid: bool = true
		for j in range(rig.get_bone_count()):
			valid = valid and rig.get_bone_global_pose(j).is_finite()
		check(valid,label+" "+term+" finite pose")
	print("CANDIDATE ",label," bones=",rig.get_bone_count()," clips=",anim.get_animation_list())
	for clip in anim.get_animation_list():
		if str(clip).to_lower()=="idle":
			anim.play(clip)
			anim.advance(0.0)
			break
func key(code: int,down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.pressed = down
	Input.parse_input_event(e)
func run() -> void:
	root.size = Vector2i(960,540)
	if not output.is_empty(): DirAccess.make_dir_recursive_absolute(output)
	var scene = load("res://scenes/open_world_exploration.tscn").instantiate()
	root.add_child(scene)
	var started: int = Time.get_ticks_msec()
	while scene.preparing and Time.get_ticks_msec()-started<90000: await process_frame
	if scene.preparing:
		push_error("FAIL: warmup")
		quit(1)
		return
	scene.select_quality(2)
	var origin: Vector3 = scene.player.position
	key(KEY_D,true)
	for i in range(90): await physics_frame
	key(KEY_D,false)
	check(scene.player.position.distance_to(origin)>1.0 and not scene.dead,"real gameplay movement in unchanged game")
	await shot("gameplay")
	scene.set_physics_process(false)
	scene.set_process(false)
	scene.survival_hud.hide()
	# Presentation-only fixtures, never part of the population or save.
	var lab := Node3D.new()
	scene.add_child(lab)
	lab.position = scene.player.position+Vector3(0,0.08,-4.0)
	var old := Visual.new()
	lab.add_child(old)
	old.position.x = -2.4
	check(old.configure(false,0),"existing survivor")
	old.animate(false,0.0)
	var infected := Visual.new()
	lab.add_child(infected)
	infected.position.x = 2.4
	check(infected.configure(true,0,true),"existing realistic infected")
	infected.animate(false,0.0)
	var names: PackedStringArray = DirAccess.get_files_at("res://assets/models/scene07_candidates")
	var n: int = 0
	for name_value in names:
		if not name_value.ends_with(".glb"): continue
		var packed = load("res://assets/models/scene07_candidates/"+name_value) as PackedScene
		check(packed!=null,"import "+name_value)
		if packed==null: continue
		var actor: Node3D = packed.instantiate()
		var pivot := Node3D.new()
		lab.add_child(pivot)
		pivot.position.x = -0.8+float(n)*1.6
		pivot.add_child(actor)
		var bounds: AABB = fit(actor,1.75)
		check(bounds.size.y>0.1 and bounds.size.x>0.1 and bounds.size.z>0.1,"3D bounds "+name_value)
		sample(actor,name_value)
		n += 1
	check(n==2,"two new characters imported")
	if DisplayServer.get_name()!="headless":
		var center: Vector3 = lab.global_position+Vector3.UP*0.9
		scene.camera.size = 7.6
		scene.camera.position = center+Vector3(0,3.5,8)
		scene.camera.look_at(center)
		await shot("lineup")
		lab.free()
		var cars := Node3D.new()
		scene.add_child(cars)
		cars.position = scene.player.position+Vector3(0,0.12,-5)
		var a := Node3D.new()
		var b := Node3D.new()
		cars.add_child(a)
		cars.add_child(b)
		a.position.x = -1.8
		b.position.x = 1.8
		Vehicles.fit(a,"pickup",Vehicles.SIZES.pickup,1)
		var imported: Node3D = load("res://assets/models/apocalypse/pickup.gltf").instantiate()
		b.add_child(imported)
		fit(imported,Vehicles.SIZES.pickup.y)
		center = cars.global_position+Vector3.UP*0.75
		scene.camera.size = 9.2
		scene.camera.position = center+Vector3(6,8,10)
		scene.camera.look_at(center)
		await shot("vehicles")
	print("SCENE07 ",JSON.stringify({"checks":checks,"failures":failures,"candidate_count":n,"player_hp":scene.health}))
	scene.queue_free()
	for i in range(12): await process_frame
	if DisplayServer.get_name()!="headless": await create_timer(0.5).timeout
	quit(0 if failures==0 else 1)
