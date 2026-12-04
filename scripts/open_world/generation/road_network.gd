extends RefCounted
## Continuous seeded road corridors. Data only, independent of chunk load order.
const Grid = preload("res://scripts/open_world/core/chunk_coordinates.gd")
const INTERVAL: float = Grid.CHUNK_SIZE*4.0
const OFFSET: float = Grid.CHUNK_SIZE*0.5
const HALF_WIDTH: float = 3.0
const SHOULDER: float = 1.5
const ROAD_COLOR: Color = Color("#555650")
const SHOULDER_COLOR: Color = Color("#8a816c")
var world_seed: int

func _init(seed_value: int = 1) -> void:
	world_seed = seed_value

func phase(axis: int,corridor: int) -> float:
	return float(posmod(hash([world_seed,axis,corridor]),65536))/65536.0*TAU

# Small meanders stay inside their original four-chunk corridors, preserving
# population generation compatibility. All coordinates are world-space.
func centerline(axis: int,corridor: int,along: float) -> float:
	var angle: float = phase(axis,corridor)
	return float(corridor)*INTERVAL+OFFSET+2.4*sin(along*0.024+angle)

func distances_at(x: float,z: float) -> Vector2:
	var vertical: int = roundi((x-OFFSET)/INTERVAL)
	var horizontal: int = roundi((z-OFFSET)/INTERVAL)
	return Vector2(absf(x-centerline(0,vertical,z)),absf(z-centerline(1,horizontal,x)))

func distance_at(x: float,z: float) -> float:
	var distances: Vector2 = distances_at(x,z)
	return minf(distances.x,distances.y)

func road_weight(x: float,z: float) -> float:
	return 1.0-smoothstep(HALF_WIDTH,HALF_WIDTH+SHOULDER,distance_at(x,z))

func color_at(x: float,z: float,ground: Color) -> Color:
	var distance: float = distance_at(x,z)
	var asphalt: float = 1.0-smoothstep(HALF_WIDTH-0.8,HALF_WIDTH,distance)
	var shoulder: float = 1.0-smoothstep(HALF_WIDTH,HALF_WIDTH+SHOULDER,distance)
	return ground.lerp(SHOULDER_COLOR,shoulder).lerp(ROAD_COLOR,asphalt)

# Reserved road strip for later buildings, vegetation and navigation.
func reserved(x: float,z: float,clearance: float = 0.0) -> bool:
	return distance_at(x,z)<=HALF_WIDTH+SHOULDER+maxf(0.0,clearance)

func describe(cell: Vector2i) -> Dictionary:
	var origin: Vector2 = Vector2(cell)*Grid.CHUNK_SIZE
	var routes: Array[Dictionary] = []
	if posmod(cell.x,4)==0:
		var corridor: int = floori(float(cell.x)/4.0)
		var a = Vector2(centerline(0,corridor,origin.y),origin.y)
		var b = Vector2(centerline(0,corridor,origin.y+Grid.CHUNK_SIZE),origin.y+Grid.CHUNK_SIZE)
		routes.append({"id":"NS:%d" % corridor,"axis":0,"start":a,"end":b,"width":HALF_WIDTH*2.0})
	if posmod(cell.y,4)==0:
		var corridor: int = floori(float(cell.y)/4.0)
		var a = Vector2(origin.x,centerline(1,corridor,origin.x))
		var b = Vector2(origin.x+Grid.CHUNK_SIZE,centerline(1,corridor,origin.x+Grid.CHUNK_SIZE))
		routes.append({"id":"EW:%d" % corridor,"axis":1,"start":a,"end":b,"width":HALF_WIDTH*2.0})
	return {"routes":routes,"intersection":routes.size()==2}
