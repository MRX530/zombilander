extends RefCounted
const OFFSET = Vector3(12,18,12)
const MIN_ZOOM = 12.0
const MAX_ZOOM = 29.0
const AIM_HEIGHT = 0.07

static func movement(input_vector: Vector2) -> Vector3:
	var right = Vector3(OFFSET.z,0,-OFFSET.x).normalized()
	var forward = Vector3(-OFFSET.x,0,-OFFSET.z).normalized()
	return (right*input_vector.x+forward*input_vector.y).limit_length(1.0)

static func touch_direction(camera: Camera3D,origin: Vector3,input_vector: Vector2) -> Vector3:
	# Correct the vertical foreshortening of an isometric camera: the arrow
	# points exactly in the direction of the finger on the screen.
	var center = camera.unproject_position(origin+Vector3(0,AIM_HEIGHT,0))
	var target = aim(camera,center+Vector2(input_vector.x,-input_vector.y)*100.0,origin)
	return horizontal_direction(origin,target)

static func follow(camera: Camera3D,position: Vector3,zoom: float,delta: float,snap: bool) -> void:
	camera.position = position+OFFSET
	camera.look_at(position+Vector3(0,0.5,0))
	var requested = clampf(zoom,MIN_ZOOM,MAX_ZOOM)
	camera.size = requested if snap else lerpf(camera.size,requested,1.0-exp(-12.0*maxf(delta,0.0)))

static func aim(camera: Camera3D,screen: Vector2,position: Vector3) -> Vector3:
	var hit = Plane(Vector3.UP,position.y+AIM_HEIGHT).intersects_ray(camera.project_ray_origin(screen),camera.project_ray_normal(screen))
	return hit if hit is Vector3 else position

static func horizontal_direction(origin: Vector3,target: Vector3) -> Vector3:
	var difference = target-origin
	difference.y = 0.0
	return difference.normalized() if difference.length_squared()>0.04 else Vector3.ZERO
