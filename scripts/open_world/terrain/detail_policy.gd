extends RefCounted
## Prop LOD. Terrain and physics retain identical geometry at every tier.
const NEAR: int = 0
const MEDIUM: int = 1
const FAR: int = 2

static func tier(cell: Vector2i,focus: Vector2i) -> int:
	var delta: Vector2i = cell-focus
	var distance: int = maxi(absi(delta.x),absi(delta.y))
	if distance==0: return NEAR
	if distance==1: return MEDIUM
	return FAR

## Distance to the closest point of the chunk, not its centre or grid index.
## The entire camera footprint plus a margin is protected. Hysteresis keeps
## thresholds stable when reversing direction; physics and streaming are unchanged.
const Grid = preload("res://scripts/open_world/core/chunk_coordinates.gd")
const MIN_VIEW_RANGE: float = 34.0
const HYSTERESIS: float = 5.0
const MEDIUM_BAND: float = 15.0

static func distance_to_cell(cell: Vector2i,focus: Vector2) -> float:
	var corner: Vector2 = Vector2(cell)*Grid.CHUNK_SIZE
	var nearest = Vector2(clampf(focus.x,corner.x,corner.x+Grid.CHUNK_SIZE),clampf(focus.y,corner.y,corner.y+Grid.CHUNK_SIZE))
	return focus.distance_to(nearest)

static func protected_radius(ortho_size: float,aspect: float) -> float:
	# Orthographic camera pitched down atan(18/sqrt(13^2+13^2)).
	# Ground diagonal includes roof/tree silhouettes and a motion margin.
	var half_width: float = ortho_size*0.5*maxf(1.0,aspect)
	var half_depth: float = ortho_size*0.5/0.69
	return maxf(MIN_VIEW_RANGE,Vector2(half_width,half_depth).length()+9.0)

static func visual_tier(cell: Vector2i,focus: Vector2,previous: int = -1,view_range: float = MIN_VIEW_RANGE) -> int:
	var distance: float = distance_to_cell(cell,focus)
	var near_limit: float = view_range+(HYSTERESIS if previous==NEAR else 0.0)
	if distance<=near_limit: return NEAR
	var medium_limit: float = view_range+MEDIUM_BAND+(HYSTERESIS if previous in [NEAR,MEDIUM] else 0.0)
	return MEDIUM if distance<=medium_limit else FAR
