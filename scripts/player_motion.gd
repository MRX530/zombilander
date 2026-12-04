extends RefCounted
const WALK_SPEED = 4.7
const RUN_SPEED = 6.9
const ACCELERATION = 80.0
const BRAKING = 115.0
const TURN_ACCELERATION = 155.0
const DODGE_SPEED = 9.5
const DODGE_DURATION = 0.24
const DODGE_COST = 24.0
const DODGE_COOLDOWN = 0.75
var velocity: Vector3 = Vector3.ZERO
var dodge_time: float = 0.0
var dodge_cooldown: float = 0.0
var dodge_direction: Vector3 = Vector3.ZERO

func reset() -> void:
	velocity = Vector3.ZERO
	dodge_time = 0.0
	dodge_cooldown = 0.0

func start_dodge(direction: Vector3, stamina: float) -> bool:
	if dodge_cooldown>0.0 or dodge_time>0.0 or stamina<DODGE_COST or direction.length_squared()<0.01:
		return false
	dodge_direction = Vector3(direction.x,0,direction.z).normalized()
	dodge_time = DODGE_DURATION
	dodge_cooldown = DODGE_COOLDOWN
	return true

func step(direction: Vector3,sprint: bool,delta: float,walk_speed: float = WALK_SPEED,run_speed: float = RUN_SPEED,accelerate: float = ACCELERATION,brake: float = BRAKING,turn_acceleration: float = TURN_ACCELERATION) -> Vector3:
	dodge_cooldown = maxf(0.0,dodge_cooldown-delta)
	if dodge_time>0.0:
		dodge_time = maxf(0.0,dodge_time-delta)
		velocity = dodge_direction*DODGE_SPEED
		return velocity
	var desired = direction.limit_length(1.0)*(run_speed if sprint else walk_speed)
	var acceleration = accelerate
	if desired.length_squared()<0.001:
		acceleration = brake
	elif velocity.length_squared()>0.1 and velocity.normalized().dot(desired.normalized())<0.7:
		acceleration = turn_acceleration
	elif desired.length_squared()<velocity.length_squared():
		acceleration = brake
	velocity = velocity.move_toward(desired,acceleration*delta)
	return velocity

func after_collision(actual_velocity: Vector3) -> void:
	velocity = Vector3(actual_velocity.x,0,actual_velocity.z).limit_length(DODGE_SPEED)
