extends CharacterBody3D
## Experimental exploration controller. No horde state, combat or save slot.
const Motion = preload("res://scripts/player_motion.gd")
var motion = Motion.new()
# Open-world human scale. The horde motor and restored vehicles retain the
# original profile; only exploration on foot uses this less abrupt gait.
const WALK_SPEED: float = 3.2
const RUN_SPEED: float = 5.8
const ACCELERATION: float = 26.0
const BRAKING: float = 42.0
const TURN_ACCELERATION: float = 48.0
const TURN_RATE: float = 15.0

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

func move_input(direction: Vector3,sprint: bool,delta: float,speed_factor: float = 1.0,driving: bool = false,speed_limit: Callable = Callable()) -> void:
	var planar: Vector3 = (motion.step(direction,sprint,delta) if driving else motion.step(direction,sprint,delta,WALK_SPEED,RUN_SPEED,ACCELERATION,BRAKING,TURN_ACCELERATION))*speed_factor
	if speed_limit.is_valid(): planar *= float(speed_limit.call(planar,delta))
	velocity.x = planar.x
	velocity.z = planar.z
	velocity.y = -0.5 if is_on_floor() else velocity.y-22.0*delta
	move_and_slide()
	motion.after_collision(velocity/maxf(0.01,speed_factor))

## Body facing follows physical displacement, not the cursor during travel.
## A committed attack snaps to its locked direction before its contact frame.
func face_motion(actual: Vector2,attack_aim: Vector2,committed: bool,delta: float) -> void:
	var facing: Vector2 = attack_aim if committed else actual
	if facing.length_squared()<0.015: return
	var wanted: float = atan2(-facing.x,-facing.y)
	rotation.y = wanted if committed else rotate_toward(rotation.y,wanted,TURN_RATE*delta)

func input_axis() -> Vector2:
	var x: float = float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT))-float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT))
	var z: float = float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN))-float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP))
	return Vector2(x,z).limit_length(1.0)
