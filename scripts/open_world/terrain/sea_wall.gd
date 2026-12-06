extends RefCounted
## A visible sea wall and water belong to the same streamed chunk as their collider.
const Grid = preload("res://scripts/open_world/core/chunk_coordinates.gd")
const SPAN: float = Grid.CHUNK_SIZE
const WATER_REACH: float = 96.0
static var concrete: StandardMaterial3D
static var water: StandardMaterial3D
static var stripe: StandardMaterial3D

static func decorate(chunk: Node3D,cell: Vector2i,bounds: Rect2i,solid: Callable) -> void:
	var edge := Vector2i.ZERO
	if cell.x==bounds.position.x: edge.x = -1
	elif cell.x==bounds.end.x-1: edge.x = 1
	if cell.y==bounds.position.y: edge.y = -1
	elif cell.y==bounds.end.y-1: edge.y = 1
	if edge==Vector2i.ZERO: return
	if concrete==null:
		concrete = material(Color("#696b61"))
		stripe = material(Color("#b89547"))
		water = material(Color("#345f68"))
		water.roughness = 0.37
	for axis in range(2):
		if edge[axis]==0: continue
		var wall := Vector3(16,0,16)
		var boundary := 0.0 if edge[axis]<0 else SPAN
		wall[axis*2] = boundary+float(edge[axis])*0.40
		var dimensions := Vector3(SPAN+0.8,10,SPAN+0.8)
		dimensions[axis*2] = 0.8
		box(chunk,wall,dimensions,concrete)
		solid.call(chunk,wall,dimensions,"SeaWall")
		var top := wall+Vector3.UP*4.78
		box(chunk,top,Vector3(dimensions.x+0.06,0.18,dimensions.z+0.06),stripe)
		var bay := Vector3(16,-4.6,16)
		bay[axis*2] = boundary+float(edge[axis])*WATER_REACH*0.5
		var extent := Vector3(SPAN,0.2,SPAN)
		extent[axis*2] = WATER_REACH
		box(chunk,bay,extent,water)
	if edge.x!=0 and edge.y!=0:
		var at := Vector3(0.0 if edge.x<0 else float(SPAN),-4.6,0.0 if edge.y<0 else float(SPAN))
		at += Vector3(edge.x,0,edge.y)*WATER_REACH*0.5
		box(chunk,at,Vector3(WATER_REACH,0.2,WATER_REACH),water)

static func material(color: Color) -> StandardMaterial3D:
	var result := StandardMaterial3D.new()
	result.albedo_color = color
	result.roughness = 0.94
	return result

static func box(parent: Node3D,at: Vector3,dimensions: Vector3,paint: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = paint
	instance.position = at
	parent.add_child(instance)
