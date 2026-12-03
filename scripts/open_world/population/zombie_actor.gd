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
	if not initialized: return
	var weight: float = 1.0-exp(-28.0*delta)
	position = position.lerp(target_position,weight)
	rotation.y = rotate_toward(rotation.y,target_rotation,delta*4.0)
