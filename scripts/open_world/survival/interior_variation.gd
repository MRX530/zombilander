extends RefCounted
## Versioned, stable variation. Does not generate stock or persisted IDs.
## Four plans per specialty: two handednesses x two furnishing arrangements.
## Palette and surface clutter come from separate identity-derived streams.
const PLAN_COUNT: int = 4
const PALETTES: Array[Color] = [Color.WHITE,Color("#d1d9cb"),Color("#c8bca8"),Color("#b9c9ce")]
static func describe(seed_value: int,site: String) -> Dictionary:
	if site.is_empty(): return {"plan":0,"palette":0,"decor":0}
	var rng = RandomNumberGenerator.new()
	rng.seed = hash([seed_value,site,0x19f31])
	return {"plan":rng.randi_range(0,PLAN_COUNT-1),"palette":rng.randi_range(0,PALETTES.size()-1),"decor":rng.randi_range(0,2)}

static func side(plan: int) -> float:
	return -1.0 if plan%2==1 else 1.0

static func point(p: Vector3,plan: int) -> Vector3:
	return Vector3(p.x*side(plan),p.y,p.z)

static func region(r: Rect2,plan: int) -> Rect2:
	return Rect2(-r.end.x,r.position.y,r.size.x,r.size.y) if side(plan)<0 else r

static func tint(color: Color,palette: int) -> Color:
	return color*PALETTES[clampi(palette,0,PALETTES.size()-1)]
