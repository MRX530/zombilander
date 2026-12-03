extends Node3D
## Visual adapter, never owns health or identity.
const Heading = preload("res://scripts/open_world/perception/stable_heading.gd")
const Visual = preload("res://scripts/character_visual.gd")
var visual: Visual
var initialized: bool = false
var target_position: Vector3
var target_rotation: float
var turn := Heading.new()

func setup(variant: int = 0) -> void:
	visual = Visual.new()
	add_child(visual)
	visual.configure(true,variant,true)
	set_meta("variant",variant)

func display(at: Vector3,facing: Vector2,delta: float,attacking: bool,distance_sq: float = 0.0,committed: bool = false) -> void:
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
	if attacking: visual.strike(0,0.40,1.0)
	# Population speed is measured, not an arbitrary constant gait rate.
	visual.animate(moving,delta,clampf(planar_speed/1.4,0.15,1.15))
	visual.apply_animation_lod(distance_sq,delta,attacking)
	initialized = true

func _process(delta: float) -> void:
	if not initialized: return
	var weight: float = 1.0-exp(-28.0*delta)
	position = position.lerp(target_position,weight)
	rotation.y = rotate_toward(rotation.y,target_rotation,delta*4.0)
