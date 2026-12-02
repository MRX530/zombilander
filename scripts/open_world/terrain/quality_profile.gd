extends RefCounted
## Visual quality only; UI resolution and gameplay remain unchanged.
enum Level { LOW, BALANCED, HIGH }
var level: int = Level.HIGH
var automatic: bool = true
var elapsed: float = 0.0
var frames: int = 0
var slow_windows: int = 0
var fast_windows: int = 0
var measured_fps: float = 0.0
func _init(mobile: bool = false) -> void:
	level = Level.BALANCED if mobile else Level.HIGH
func reset_samples() -> void:
	elapsed = 0.0
	frames = 0
	slow_windows = 0
	fast_windows = 0
func sample(delta: float) -> bool:
	if not automatic or not is_finite(delta) or delta<=0.0: return false
	if delta>0.5:
		reset_samples()
		return false
	elapsed += delta
	frames += 1
	if elapsed<2.0: return false
	measured_fps = frames/elapsed
	elapsed = 0.0
	frames = 0
	slow_windows = slow_windows+1 if measured_fps<29.0 else 0
	fast_windows = fast_windows+1 if measured_fps>54.0 else 0
	var previous: int = level
	if slow_windows>=2 and level>Level.LOW:
		level -= 1
		reset_samples()
	elif fast_windows>=5 and level<Level.HIGH:
		level += 1
		reset_samples()
	return level!=previous
func choose(value: int) -> void:
	level = clampi(value,Level.LOW,Level.HIGH)
	automatic = false
	reset_samples()
func shadow_distance(mobile: bool) -> float:
	return [12.0,22.0,32.0][level] if mobile else [18.0,32.0,48.0][level]
func particle_fraction() -> float:
	return [0.35,0.70,1.0][level]
func build_usec(mobile: bool) -> int:
	return [1300,2000,2500][level] if mobile else [1800,3000,4000][level]

func render_scale(mobile: bool) -> float:
	return [0.65,0.85,1.0][level] if mobile else [0.72,0.90,1.0][level]
