extends RefCounted
## Screen axes: positive X right, positive Y down. Project onto terrain plane
## using the actual camera, preserving analog magnitude independently of tilt.
static func world_direction(camera: Camera3D,axis: Vector2) -> Vector3:
	if axis.length_squared()<0.000001: return Vector3.ZERO
	var right: Vector3 = camera.global_transform.basis.x
	var up: Vector3 = camera.global_transform.basis.y
	var backward: Vector3 = camera.global_transform.basis.z
	var screen: Vector3 = right*axis.x-up*axis.y
	if absf(backward.y)>0.001:
		screen -= backward*(screen.y/backward.y)
	screen.y = 0.0
	return screen.normalized()*minf(axis.length(),1.0)

static func pointer_direction(camera: Camera3D,screen: Vector2,origin: Vector3) -> Vector3:
	var hit = Plane(Vector3.UP,origin.y).intersects_ray(camera.project_ray_origin(screen),camera.project_ray_normal(screen))
	if not hit is Vector3: return Vector3.ZERO
	var offset: Vector3 = hit-origin
	offset.y = 0.0
	return offset.normalized() if offset.length_squared()>0.0025 else Vector3.ZERO
