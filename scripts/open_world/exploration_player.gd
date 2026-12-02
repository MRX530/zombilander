extends CharacterBody3D
## Experimental exploration controller. No horde state, combat or save slot.
const Motion = preload("res://scripts/player_motion.gd")
var motion = Motion.new()

func setup() -> void:
	var capsule = CapsuleShape3D.new()
	capsule.radius = 0.31
	capsule.height = 1.75
	var collider = CollisionShape3D.new()
	collider.shape = capsule
	collider.position.y = 0.875
	add_child(collider)
	var visual = MeshInstance3D.new()
	var mesh = CapsuleMesh.new()
	mesh.radius = 0.31
	mesh.height = 1.75
	visual.mesh = mesh
	var material = StandardMaterial3D.new()
	material.albedo_color = Color("#b58e54")
	visual.material_override = material
	visual.position.y = 0.875
	add_child(visual)
	floor_snap_length = 0.35

func move_input(direction: Vector3,sprint: bool,delta: float) -> void:
	var planar: Vector3 = motion.step(direction,sprint,delta)
	velocity.x = planar.x
	velocity.z = planar.z
	velocity.y = -0.5 if is_on_floor() else velocity.y-22.0*delta
	move_and_slide()
	motion.after_collision(velocity)

func input_direction() -> Vector3:
	var x: float = float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT))-float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT))
	var z: float = float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN))-float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP))
	# Camera-relative isometric movement.
	return (Vector3(-1,0,1).normalized()*x+Vector3(1,0,1).normalized()*z).limit_length(1.0)
