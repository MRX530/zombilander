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
