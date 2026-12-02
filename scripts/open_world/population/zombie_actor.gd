extends Node3D
## Visual adapter, never owns health or identity.
const Visual = preload("res://scripts/character_visual.gd")
var visual: Visual
var initialized: bool = false
var target_position: Vector3
var target_rotation: float

func setup() -> void:
	visual = Visual.new()
	add_child(visual)
	visual.configure(true,0)

func display(at: Vector3,facing: Vector2,delta: float,attacking: bool,distance_sq: float = 0.0) -> void:
	var moving: bool = initialized and target_position.distance_to(at)>0.005
	target_position = at
	if facing.length_squared()>0.001: target_rotation = atan2(-facing.x,-facing.y)
	if not initialized:
		visual.reset_actor_pose()
		target_rotation = atan2(-facing.x,-facing.y) if facing.length_squared()>0.001 else 0.0
	if not initialized or position.distance_to(at)>3.0:
		position = at
		rotation.y = target_rotation
	if attacking: visual.strike(0,0.40,1.0)
	visual.animate(moving,delta,0.8)
	visual.apply_animation_lod(distance_sq,delta,attacking)
	initialized = true

func _process(delta: float) -> void:
	if not initialized: return
	var weight: float = 1.0-exp(-28.0*delta)
	position = position.lerp(target_position,weight)
	rotation.y = lerp_angle(rotation.y,target_rotation,weight)
