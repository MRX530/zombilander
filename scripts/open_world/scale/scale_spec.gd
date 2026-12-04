extends Resource
## Local X is width, Y is height, and Z is depth. All distances are metres.
const ID := "finite_v3"
@export var fixtures: Dictionary
@export var buildings: Dictionary
@export var actor_height_range: Vector2 = Vector2(1.75,1.90)
@export var fit_tolerance: float = 0.12

func dimensions(kind: String,variant: int = 0) -> Vector3:
	if fixtures.has(kind): return fixtures[kind]
	var choices: Array = buildings.get(kind,[])
	if choices.is_empty(): return Vector3.ZERO
	return choices[posmod(variant,choices.size())]

func footprint(kind: String,variant: int,yaw: float = 0.0) -> Vector2:
	var size := dimensions(kind,variant)
	var c := absf(cos(yaw))
	var s := absf(sin(yaw))
	return Vector2(c*size.x+s*size.z,s*size.x+c*size.z)

func fits_parcel(kind: String,variant: int,parcel: Vector2,yaw: float = 0.0) -> bool:
	var needed := footprint(kind,variant,yaw)
	return needed.x>0.0 and needed.x<=parcel.x+0.0001 and needed.y<=parcel.y+0.0001

func fits_model(kind: String,variant: int,bounds: AABB) -> bool:
	if absf(bounds.position.y)>fit_tolerance: return false
	if kind=="player":
		return bounds.size.y>=actor_height_range.x-fit_tolerance and bounds.size.y<=actor_height_range.y+fit_tolerance and bounds.size.x<=2.40 and bounds.size.z<=1.15
	var target := dimensions(kind,variant)
	if kind in ["door","double_door"]:
		# The contract measures the free opening; the frame and open leaf
		# have their own envelope and cannot reduce the clear passage.
		return absf(bounds.size.x-target.x-0.22)<=fit_tolerance and absf(bounds.size.y-target.y-0.11)<=fit_tolerance
	var error := (bounds.size-target).abs()
	return target.x>0 and maxf(error.x,maxf(error.y,error.z))<=fit_tolerance
