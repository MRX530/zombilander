extends RefCounted
## Spatial grid shared by generation, streaming and populations.
const CHUNK_SIZE: float = 32.0

static func cell_at(position: Vector2) -> Vector2i:
	return Vector2i(floori(position.x/CHUNK_SIZE),floori(position.y/CHUNK_SIZE))
