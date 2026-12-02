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
		walk_clip = find_clip(["walk", "run", "move"])
		attack_clip = find_clip(["attack", "melee", "punch", "bite"])
		for clip_name in [idle_clip, walk_clip]:
			if clip_name != &"":
				animator.get_animation(clip_name).loop_mode = Animation.LOOP_LINEAR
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

func find_clip(terms: Array) -> StringName:
	for term in terms:
		for key in animator.get_animation_list():
			if String(key).to_lower().contains(term):
				return key
	return &""

func animate(moving: bool, delta: float) -> void:
	if model == null:
		return
	cycle += delta * (9.0 if moving else 2.0)
	attack_timer = maxf(0.0, attack_timer - delta)
	var clip = walk_clip if moving else idle_clip
	if animator != null and attack_timer > 0.0 and attack_clip != &"":
		clip = attack_clip
	if animator != null and clip != &"":
		if animator.current_animation != clip:
			animator.play(clip, 0.12)
		rotation.z = 0.0
	else:
		# A lightweight whole-model movement fallback for assets without suitable clips.
		rotation.z = sin(cycle) * (0.065 if moving else 0.012)
	rotation.x = -sin(attack_timer / 0.32 * PI) * 0.18 if attack_timer > 0.0 else 0.0
	if bat != null:
		bat.rotation.x = 0.8 + sin(attack_timer / 0.32 * PI) * 1.4
		bat.position.z = 0.28 + sin(attack_timer / 0.32 * PI) * 0.4

func strike() -> void:
	attack_timer = 0.32
	if animator != null and attack_clip != &"":
		animator.stop()
		animator.play(attack_clip)

func set_frozen(value: bool) -> void:
	if animator != null:
		animator.speed_scale = 0.0 if value else 1.0
