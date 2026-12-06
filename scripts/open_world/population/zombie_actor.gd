extends Node3D
## Visual adapter, never owns health or identity.
const Heading = preload("res://scripts/open_world/perception/stable_heading.gd")
const Visual = preload("res://scripts/character_visual.gd")
const Combat = preload("res://scripts/open_world/population/zombie_combat.gd")
var visual: Visual
var initialized: bool = false
var target_position: Vector3
var target_rotation: float
var turn := Heading.new()
const RECOIL_TIME: float = 0.28
var recoil: Vector3 = Vector3.ZERO
var recoil_clock: float = 0.0
var falling: bool = false
var fallback_fall: bool = false
var fall_clock: float = 0.0
var fall_start: Vector3 = Vector3.ZERO

# Presentation only: the authoritative actor and collision envelope never move.
func impact(direction: Vector3 = Vector3.ZERO) -> void:
	visual.react_hit()
	var away := Vector3(direction.x,0,direction.z).normalized()
	if away==Vector3.ZERO: away = global_basis.z.normalized()
	recoil = away*0.20
	recoil_clock = RECOIL_TIME

func reset_response() -> void:
	recoil = Vector3.ZERO
	recoil_clock = 0.0
	falling = false
	fallback_fall = false
	fall_clock = 0.0
	visual.position = Vector3.ZERO

func begin_retirement() -> float:
	initialized = false
	visual.position = Vector3.ZERO
	recoil_clock = 0.0
	visual.reset_animation_lod()
	fall_start = visual.rotation
	fallback_fall = not visual.begin_death()
	falling = true
	fall_clock = 0.0
	# Hold the final pose briefly. Keep the total bounded even for long clips.
	if fallback_fall: return 3.0
	var clip: Animation = visual.animator.get_animation(visual.death_clip)
	var duration: float = clampf(clip.length,0.35,2.4)
	visual.animator.speed_scale = clip.length/duration
	return duration+1.8

func step_response(delta: float) -> void:
	if falling:
		fall_clock += delta
		if fallback_fall:
			var animation_t: float = smoothstep(0.0,0.65,fall_clock)
			visual.rotation = fall_start.lerp(Vector3(-PI*0.49,fall_start.y,0),animation_t)
			visual.position.y = 0.10*animation_t
		return
	recoil_clock = maxf(0.0,recoil_clock-delta)
	var t: float = recoil_clock/RECOIL_TIME
	visual.position = global_basis.inverse()*recoil*sin(t*PI)

func setup(variant: int = 0) -> void:
	visual = Visual.new()
	add_child(visual)
	visual.configure(true,variant,true)
	visual.calibrate_explorer_gait()
	set_meta("variant",variant)

func display(at: Vector3,facing: Vector2,delta: float,attacking: bool,distance_sq: float = 0.0,committed: bool = false,windup_left: float = -1.0,cooldown_left: float = -1.0) -> void:
	var planar_speed: float = Vector2(at.x-target_position.x,at.z-target_position.z).length()/maxf(delta,0.001) if initialized else 0.0
	var moving: bool = planar_speed>0.10
	target_position = at
	if not initialized:
		reset_response()
		visual.reset_actor_pose()
		target_rotation = turn.reset(facing)
	else:
		target_rotation = turn.observe(facing,delta,committed or attacking)
	if not initialized or position.distance_to(at)>3.0:
		position = at
		rotation.y = target_rotation
	# A newly presented or recycled model may already be in a real windup.
	# Sample from the population clock rather than restarting its animation.
	var elapsed: float = -1.0
	if windup_left>0.0:
		elapsed = clampf(Combat.WINDUP-windup_left,0.0,Combat.WINDUP)
	elif cooldown_left>0.0 and cooldown_left<=Combat.RECOVERY and (visual.attack_timer>0.0 or not initialized):
		elapsed = Combat.WINDUP+Combat.RECOVERY-cooldown_left
	if attacking or (elapsed>=0.0 and visual.attack_timer<=0.0): visual.strike(0,Combat.WINDUP,Combat.RECOVERY)
	if elapsed<0.0 and windup_left>=0.0 and visual.attack_timer>0.0: visual.cancel_strike()
	if committed or attacking: rotation.y = target_rotation
	# Population speed is measured, not an arbitrary constant gait rate.
	visual.animate_world_actor(planar_speed if moving else 0.0,delta,elapsed)
	visual.apply_animation_lod(distance_sq,delta,attacking or committed)
	initialized = true

func _process(delta: float) -> void:
	step_response(delta)
	if not initialized: return
	var weight: float = 1.0-exp(-28.0*delta)
	position = position.lerp(target_position,weight)
	rotation.y = rotate_toward(rotation.y,target_rotation,delta*4.0)
