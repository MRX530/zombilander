extends Node3D
## INT-C03: metric stair geometry, floor opening and a continuous capsule ramp.
## The stair is a single collision surface to avoid riser snagging; the visible
## treads are actual meshes, not an instantaneous change of level.
const RISE: float = 3.10
const WIDTH: float = 1.24
const X: float = 1.30
const BOTTOM: float = 3.10
const TOP: float = -1.70
const STEPS: int = 18
const HOLE := Rect2(0.60,-1.70,1.40,5.10)
var upper: Node3D
var level: int = 0
var ramp: StaticBody3D
var visual: Node3D
var original_ceiling: CollisionShape3D
var original_disabled: bool

func block(parent: Node3D,at: Vector3,size: Vector3,color: Color,solid: bool) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	node.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.92
	node.material_override = mat
	parent.add_child(node)
	node.position = at
	if solid:
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var bounds := BoxShape3D.new()
		bounds.size = size
		shape.shape = bounds
		body.add_child(shape)
		node.add_child(body)
	return node

func build(upper_room: Node3D) -> void:
	upper = upper_room
	# The former single-storey ceiling spans the entire footprint. Disable
	# that one collider only while the experimental two-storey deck is present.
	var home: Node3D = get_parent().get_parent()
	var volumes:Node=home.get_node_or_null("SolidVolumes")
	for child in volumes.get_children() if volumes!=null else []:
		if child is CollisionShape3D and child.shape is BoxShape3D and is_equal_approx(child.shape.size.y,0.14) and is_equal_approx(child.shape.size.x,home.dimensions.x) and is_equal_approx(child.shape.size.z,home.dimensions.z):
			original_ceiling = child
			original_disabled = child.disabled
			child.set_deferred("disabled",true)
			break
	visual = Node3D.new()
	visual.name = "StairTreadsAndRails"
	add_child(visual)
	var start := Vector3(X,0,BOTTOM)
	var finish := Vector3(X,RISE,TOP)
	var span: float = start.distance_to(finish)
	ramp = StaticBody3D.new()
	ramp.name = "ContinuousStairCollision"
	add_child(ramp)
	ramp.rotation.x = atan2(RISE,BOTTOM-TOP)
	ramp.position = (start+finish)*0.5-ramp.basis.y*0.08
	var shape := CollisionShape3D.new()
	var slab := BoxShape3D.new()
	slab.size = Vector3(WIDTH,0.16,span)
	shape.shape = slab
	ramp.add_child(shape)
	var run: float = (BOTTOM-TOP)/STEPS
	var step: float = RISE/STEPS
	for i in range(STEPS):
		var y: float = (i+1)*step
		var z: float = BOTTOM-(i+0.5)*run
		block(visual,Vector3(X,y-step*0.5,z),Vector3(WIDTH,step,run+0.012),Color("#8e8170"),false)
		block(visual,Vector3(X,y-0.015,z+run*0.45),Vector3(WIDTH+0.02,0.030,0.055),Color("#b0a493"),false)
	# Side rails stop the capsule from stepping off the inclined run. Real
	# collision panels are inclined with the ramp, not a rectangular blocker.
	for side in [-1.0,1.0]:
		var rail := block(visual,Vector3(X+side*(WIDTH*0.5+0.045),0,0),Vector3(0.09,0.85,span-0.70),Color("#514b43"),true)
		rail.rotation.x = ramp.rotation.x
		rail.position = (start+finish)*0.5+Vector3(side*(WIDTH*0.5+0.045),0,0)+rail.basis.y*0.42-rail.basis.z*0.35
	# Guard the opening on the upper floor; leave only the actual top exit.
	for side in [-1.0,1.0]:
		block(upper,Vector3(X+side*0.74,0.48,0.85),Vector3(0.09,0.96,5.10),Color("#59564e"),true)
	block(upper,Vector3(X,0.48,3.42),Vector3(1.48,0.96,0.10),Color("#59564e"),true)
	upper.hide()
	hide()

func floor_for(local: Vector3) -> int:
	# Hysteresis prevents oscillation while walking over the top nosing.
	if level==0 and local.y>=RISE-0.09: level=1
	elif level==1 and local.y<RISE-0.22: level=0
	return level

func set_view(active: bool,selected: int) -> void:
	visible = active
	upper.visible = active and selected==1

func on_stair(local: Vector3) -> bool:
	return absf(local.x-X)<WIDTH*0.5 and local.z<BOTTOM and local.z>TOP-0.10 and local.y>0.22 and local.y<RISE-0.12

func _exit_tree() -> void:
	if is_instance_valid(original_ceiling): original_ceiling.set_deferred("disabled",original_disabled)
