extends RefCounted
## Shared measurement contract derived from the actual exterior descriptor.
## Local +Z always denotes the facade; the cutaway camera stays canonical.
const SPEC = preload("res://resources/open_world/scale_v3.tres")
const ExternalCatalog=preload("res://scripts/open_world/generation/external_building_catalog.gd")

static func describe(data: Dictionary) -> Dictionary:
	var front: Vector2 = data.facing
	var size: Vector2 = data.footprint
	var kind: String = data.kind
	var pilot: bool = data.get("scale_v3",false)
	var width: float = size.y if absf(front.x)>0.5 else size.x
	var depth: float = size.x if absf(front.x)>0.5 else size.y
	var height: float = data.height
	var wall_height: float = height
	var flat: bool = kind!="house" or posmod(hash(data.id),6)%3==0
	var door := Vector2(2.15,2.35) if kind=="warehouse" else Vector2(1.05,2.0)
	var window_width: float = 0.86
	var window_offset: float = width*0.29
	var window_height: float = 0.90
	var window_y: float = 1.52
	var paired: bool = kind!="warehouse"
	if kind=="shop":
		window_width = width*0.25
		window_offset = width*0.27
		window_height = 1.36
		window_y = 1.42
	if pilot:
		var physical: Vector3 = SPEC.dimensions(kind,int(data.variant))
		width = physical.x
		depth = physical.z
		flat = kind not in ["house","warehouse"]
		if kind=="house":
			wall_height = height*0.73
			door = Vector2(0.9,2.1)
			window_width = width*0.23
			window_offset = width*0.27
			window_height = 0.86
			window_y = 1.55
		elif kind=="warehouse":
			wall_height = height*0.82
			door = Vector2(3.45,3.40)
		else:
			wall_height = height-0.24
			door = Vector2(1.8,2.2)
			paired = kind=="shop"
			window_offset = width*0.29
			window_width = width*0.24
			window_height = 1.28
			window_y = 1.46
	if not pilot and kind=="house":
		window_width=minf(.94,(width-1.35)*.5-.18)
		window_offset=(width+1.35)*.25
		window_height=.91
		window_y=1.475
	# Industrial halls are tall single spaces; do not invent a second storey.
	var upper: bool = wall_height>=5.0 and kind in ["house","shop","clinic","school"]
	var rise: float = wall_height*0.5 if upper else wall_height
	if data.get("external_asset","").begins_with("vinish_"):
		flat=false
		upper=data.external_asset=="vinish_storefront" or bool(ExternalCatalog.ITEMS.get(data.external_asset,{}).get("upper",false))
		wall_height=minf(height*0.84,6.4) if upper else minf(height,3.45)
		rise=wall_height*0.5 if upper else wall_height
	if data.get("regional_upper",false):
		height=5.92
		wall_height=5.92
		flat=int(data.get("urban_design",0))!=2
		upper=true
		rise=3.10
	if data.get("two_storey_authored",false):
		# Keep the underlying assembly dimensions for legacy collisions and
		# parcel allocation. The architecture profile describes the authored shell.
		height=6.75
		wall_height=5.92
		flat=true
		upper=true
		rise=3.10
		window_offset=(width+1.48)*.25
		window_width=minf(1.30,(width-1.48)*.5-.35)
		window_height=1.05
		window_y=1.475
	return {"width":width,"depth":depth,"height":height,"wall_height":wall_height,"front":front,"yaw":atan2(front.x,front.y),"flat":flat,"upper":upper,"rise":rise,"door":door,"window_width":window_width,"window_offset":window_offset,"window_height":window_height,"window_y":window_y,"paired":paired,"upper_windows":upper and kind=="house","regional_upper":data.get("regional_upper",false)}

static func levels(profile: Dictionary,basement: bool) -> Array[int]:
	var result: Array[int] = [0]
	if basement: result.push_front(-1)
	if profile.upper: result.append(1)
	if profile.flat: result.append(2)
	return result

static func elevation(profile: Dictionary,level: int) -> float:
	if level==-1: return -2.8
	if level==1: return profile.rise
	if level==2: return profile.height+0.20
	return 0.0
