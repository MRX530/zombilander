extends Node3D
## Visual adapter, never owns health or identity.
const Visual = preload("res://scripts/character_visual.gd")
var visual: Visual
var initialized: bool = false

func setup() -> void:
	visual = Visual.new()
	add_child(visual)
	visual.configure(true,0)

func display(at: Vector3,facing: Vector2,delta: float,attacking: bool,distance_sq: float = 0.0) -> void:
	var moving: bool = initialized and position.distance_to(at)>0.005
	position = at
	if facing.length_squared()>0.001: rotation.y = atan2(-facing.x,-facing.y)
	if attacking: visual.strike(0,0.40,1.0)
	visual.animate(moving,delta,0.8)
	visual.apply_animation_lod(distance_sq,delta,attacking)
	initialized = true
