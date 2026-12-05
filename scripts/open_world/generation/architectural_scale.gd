extends RefCounted
## C7.1: measured source door leaves / opening, metres in pinned GLBs.
## Scale is an asset property, NEVER a plot fallback. Unknown entrance
## geometry remains at source scale until independently measured.
const ACTOR_HEIGHT:float=1.75
const MIN_DOOR_HEIGHT:float=2.10
# [width,height,source center X, source front Z]
const DOORS={
	"vinish_boarded_house":[1.0,2.10,0.0,3.435],
	"vinish_modern":[1.10,2.60,3.05,3.935],
	"vinish_bungalow":[0.95,2.15,-0.425,4.420],
	"vinish_cottage":[0.94,1.95,0.0,2.615],
	"vinish_container":[0.90,2.05,2.65,1.140],
	"vinish_shack":[1.02,1.95,-0.843,1.592],
	"vinish_motel":[0.90,2.10,0.817,3.420],
}
static func factor(id:String)->float:
	if not DOORS.has(id):return 1.0
	# Round up to centimetre precision, with epsilon for exactly 2.10.
	return maxf(1.0,ceilf((MIN_DOOR_HEIGHT/float(DOORS[id][1]))*100.0-0.00001)/100.0)

static func door_height(id:String)->float:
	return float(DOORS[id][1])*factor(id) if DOORS.has(id) else 0.0
