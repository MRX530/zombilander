extends RefCounted
## Continuous world-space elevation. No scene or population dependencies.
var world_seed: int
var broad: FastNoiseLite
var detail: FastNoiseLite

func _init(seed_value: int = 1) -> void:
	world_seed = seed_value
	broad = FastNoiseLite.new()
	broad.seed = int(world_seed & 0x7fffffff)
	broad.frequency = 0.012
	broad.fractal_octaves = 3
	detail = FastNoiseLite.new()
	detail.seed = int((world_seed ^ 0x53a91) & 0x7fffffff)
	detail.frequency = 0.055
	detail.fractal_octaves = 2

func height_at(x: float,z: float) -> float:
	return broad.get_noise_2d(x,z)*4.0 + detail.get_noise_2d(x,z)*0.65

func normal_at(x: float,z: float) -> Vector3:
	var d: float = 0.5
	return Vector3(height_at(x-d,z)-height_at(x+d,z),2.0*d,height_at(x,z-d)-height_at(x,z+d)).normalized()
