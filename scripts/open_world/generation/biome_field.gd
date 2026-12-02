extends RefCounted
## Seeded continuous land-use and moisture fields. No scene or actor dependencies.
## Region IDs are stable; a region describes land suitability, not a spawned town.
enum Kind { GRASSLAND, WOODLAND, SETTLEMENT }
const PALETTE: Array[Color] = [Color("#777e51"), Color("#465a3e"), Color("#827c69")]
var moisture: FastNoiseLite
var settlement: FastNoiseLite
var variation: FastNoiseLite

func _init(world_seed: int = 1) -> void:
	moisture = make_field(world_seed ^ 0x35f73,0.006,3)
	settlement = make_field(world_seed ^ 0x91ab7,0.0035,2)
	variation = make_field(world_seed ^ 0x82c13,0.07,2)

static func make_field(seed_value: int,frequency_value: float,octaves: int) -> FastNoiseLite:
	var field = FastNoiseLite.new()
	field.seed = int(seed_value & 0x7fffffff)
	field.frequency = frequency_value
	field.fractal_octaves = octaves
	return field

# Weights form a partition of unity. All samples use global coordinates.
func weights_at(x: float,z: float) -> Vector3:
	var woods: float = smoothstep(-0.14,0.22,moisture.get_noise_2d(x,z))
	var built: float = smoothstep(0.12,0.40,settlement.get_noise_2d(x,z))
	return Vector3((1.0-woods)*(1.0-built),woods*(1.0-built),built)

static func dominant(weights: Vector3) -> int:
	if weights.z>=weights.x and weights.z>=weights.y: return Kind.SETTLEMENT
	if weights.y>=weights.x: return Kind.WOODLAND
	return Kind.GRASSLAND

func describe(x: float,z: float) -> Dictionary:
	var weights: Vector3 = weights_at(x,z)
	return {
		"biome":dominant(weights),
		"weights":weights,
		"vegetation_density":clampf(weights.dot(Vector3(0.30,0.85,0.08)),0.0,1.0),
		"structure_suitability":clampf(weights.dot(Vector3(0.12,0.03,0.90)),0.0,1.0)
	}

func color_at(x: float,z: float) -> Color:
	var weights: Vector3 = weights_at(x,z)
	var tint: Color = PALETTE[0]*weights.x+PALETTE[1]*weights.y+PALETTE[2]*weights.z
	var shade: float = 1.0+variation.get_noise_2d(x,z)*0.12
	return Color(tint.r*shade,tint.g*shade,tint.b*shade,1.0)
