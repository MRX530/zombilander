extends Node3D

var animator: AnimationPlayer
var idle_clip: StringName
var walk_clip: StringName
var attack_clip: StringName
var model: Node3D
var attack_timer: float = 0.0
var cycle: float = 0.0
var zombie: bool = false
var bat: MeshInstance3D
var weapon_prop: Node3D
var run_clip: StringName
var hit_timer: float = 0.0
var dodge_timer: float = 0.0
var blend: float = 0.0
var variant: int = 0
var mesh_materials: Array[StandardMaterial3D] = []
var original_tints: Array[Color] = []
var skeleton: Skeleton3D
var hand_index: int = -1

func configure(is_zombie: bool) -> bool:
	zombie = is_zombie
	var path = "res://assets/models/zombie.glb" if zombie else "res://assets/models/survivor.glb"
	if not ResourceLoader.exists(path):
		push_error("Missing character model: " + path + ". Run tools/fetch_assets.py first.")
		return false
	var scene = load(path) as PackedScene
	if scene == null:
		return false
	model = scene.instantiate() as Node3D
	if model == null:
		return false
	add_child(model)
	# Normalize visual bounds independently from the gameplay body.
	var bounds = AABB()
	var found = false
	for item in model.find_children("*", "MeshInstance3D", true, false):
		var mesh = item as MeshInstance3D
		if mesh.mesh == null:
			continue
		var local_bounds = model.global_transform.affine_inverse() * mesh.global_transform * mesh.get_aabb()
		bounds = bounds.merge(local_bounds) if found else local_bounds
		found = true
	if found and bounds.size.y > 0.01:
		var factor = 1.75 / bounds.size.y
		model.scale *= factor
		model.position = -Vector3(bounds.get_center().x, bounds.position.y, bounds.get_center().z) * factor
	# glTF characters typically face +Z; gameplay faces -Z.
	rotation.y = PI
	var players = model.find_children("*", "AnimationPlayer", true, false)
	if not players.is_empty():
		animator = players[0] as AnimationPlayer
		idle_clip = find_clip(["idle", "stand"])
		walk_clip = find_clip(["walk", "move", "run"])
		run_clip = find_clip(["run","sprint"])
		attack_clip = find_clip(["attack", "melee", "punch", "bite"])
		for clip_name in [idle_clip, walk_clip, run_clip]:
			if clip_name != &"":
				animator.get_animation(clip_name).loop_mode = Animation.LOOP_LINEAR
	for item in model.find_children("*","MeshInstance3D",true,false):
		var piece = item as MeshInstance3D
		if piece.mesh==null: continue
		for i in range(piece.mesh.get_surface_count()):
			var original = piece.get_active_material(i)
			if original is StandardMaterial3D:
				var material = original.duplicate() as StandardMaterial3D
				material.roughness = 0.88
				piece.set_surface_override_material(i,material)
				mesh_materials.append(material)
				original_tints.append(material.albedo_color)
	var bones = model.find_children("*","Skeleton3D",true,false)
	if not bones.is_empty():
		skeleton = bones[0] as Skeleton3D
		for i in range(skeleton.get_bone_count()):
			var bone_name = skeleton.get_bone_name(i).to_lower()
			if "hand" in bone_name and ("right" in bone_name or bone_name.ends_with(".r") or bone_name.ends_with("_r")) and not "finger" in bone_name:
				hand_index = i
				break
	set_variant(0 if not zombie else 4)
	if not zombie:
		bat = MeshInstance3D.new()
		var cylinder = CylinderMesh.new()
		cylinder.top_radius = 0.045
		cylinder.bottom_radius = 0.075
		cylinder.height = 0.8
		bat.mesh = cylinder
		var mat = StandardMaterial3D.new()
		mat.albedo_color = Color("#765338")
		bat.material_override = mat
		add_child(bat)
		bat.position = Vector3(-0.48, 0.85, 0.28)
		bat.rotation.x = 0.8
	return true

func set_variant(index: int) -> void:
	variant = index
	var tints = [Color("#b8beb0"),Color("#a8b9aa"),Color("#c0ad90"),Color("#9eabb7"),Color("#9ca994"),Color("#b9b19a"),Color("#8ba59a"),Color("#9c9186")]
	var tint: Color = tints[posmod(index,tints.size())]
	for i in range(mesh_materials.size()):
		mesh_materials[i].albedo_color = original_tints[i]*tint

func react_hit() -> void:
	hit_timer = 0.18

func react_dodge() -> void:
	dodge_timer = 0.24

func find_clip(terms: Array) -> StringName:
	for term in terms:
		for key in animator.get_animation_list():
			if String(key).to_lower().contains(term):
				return key
	return &""

func animate(moving: bool, delta: float, pace: float = 1.0) -> void:
	if model == null:
		return
	cycle += delta * (9.0*pace if moving else 2.0)
	attack_timer = maxf(0.0, attack_timer - delta)
	hit_timer = maxf(0.0,hit_timer-delta)
	dodge_timer = maxf(0.0,dodge_timer-delta)
	blend = lerpf(blend,1.0 if moving else 0.0,1.0-exp(-14.0*delta))
	var clip = walk_clip if moving else idle_clip
	if moving and pace>1.25 and run_clip!=&"": clip = run_clip
	if animator != null and attack_timer > 0.0 and attack_clip != &"":
		clip = attack_clip
	if animator != null and clip != &"":
		if animator.current_animation != clip:
			animator.play(clip, 0.12)
		animator.speed_scale = pace if moving and attack_timer<=0.0 else 1.0
		rotation.z = 0.0
	else:
		# A lightweight whole-model movement fallback for assets without suitable clips.
		rotation.z = sin(cycle) * (0.025 if moving else 0.008)
	var lean = -sin(attack_timer / 0.32 * PI)*0.18 if attack_timer>0.0 else (0.07*blend if zombie else 0.025*blend)
	lean += sin(hit_timer/0.18*PI)*0.18
	if dodge_timer>0.0: lean -= sin(dodge_timer/0.24*PI)*0.35
	rotation.x = lerpf(rotation.x,lean,1.0-exp(-24.0*delta))
	if skeleton!=null and hand_index>=0 and bat!=null:
		var hand = to_local(skeleton.to_global(skeleton.get_bone_global_pose(hand_index).origin))
		if hand.is_finite() and hand.length()<3.0:
			bat.position = hand
			if weapon_prop!=null: weapon_prop.position = hand
	if weapon_prop != null:
		weapon_prop.rotation.x = 0.35+sin(attack_timer / 0.32 * PI)*0.9
	if bat != null:
		bat.rotation.x = 0.8 + sin(attack_timer / 0.32 * PI) * 1.4
		if hand_index<0:
			bat.position.z = 0.28 + sin(attack_timer / 0.32 * PI) * 0.4

func strike() -> void:
	attack_timer = 0.32
	if animator != null and attack_clip != &"":
		animator.stop()
		animator.play(attack_clip)

func set_frozen(value: bool) -> void:
	if animator != null:
		animator.speed_scale = 0.0 if value else 1.0

func prop_box(parent: Node3D, size: Vector3, pos: Vector3, color: Color) -> MeshInstance3D:
	var node = MeshInstance3D.new()
	var shape = BoxMesh.new()
	shape.size = size
	node.mesh = shape
	var material = StandardMaterial3D.new()
	material.albedo_color = color
	node.material_override = material
	parent.add_child(node)
	node.position = pos
	return node

func set_weapon(kind: int) -> void:
	if bat==null:
		return
	bat.visible = kind==0
	if weapon_prop!=null:
		weapon_prop.queue_free()
		weapon_prop = null
	if kind==0:
		return
	weapon_prop = Node3D.new()
	add_child(weapon_prop)
	weapon_prop.position = Vector3(-0.47,0.85,0.28)
	if kind==1:
		prop_box(weapon_prop,Vector3(0.09,0.82,0.09),Vector3(0,0,0),Color("#795837"))
		prop_box(weapon_prop,Vector3(0.32,0.25,0.11),Vector3(0.08,0.34,0),Color("#929b9d"))
		weapon_prop.rotation.x = 0.55
	else:
		prop_box(weapon_prop,Vector3(0.13,0.13,0.70),Vector3(0,0,0.1),Color("#76543a"))
		prop_box(weapon_prop,Vector3(0.78,0.07,0.10),Vector3(0,0,0.33),Color("#737d81"))
		prop_box(weapon_prop,Vector3(0.44,0.025,0.025),Vector3(0,0,-0.02),Color("#d0c5a3"))
