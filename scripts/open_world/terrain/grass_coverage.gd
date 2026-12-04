extends RefCounted
## One seeded continuous growth field shared by placement and terrain color.
## Terrain stores the field in vertex alpha; no per-chunk masks or textures.
static func field(seed_value: int) -> FastNoiseLite:
	var noise := FastNoiseLite.new()
	noise.seed = seed_value ^ 0x51313
	noise.frequency = 0.13
	noise.fractal_octaves = 3
	return noise

static func sample(noise: FastNoiseLite,x: float,z: float) -> float:
	return smoothstep(-0.38,0.30,noise.get_noise_2d(x,z))
