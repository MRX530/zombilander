extends RefCounted

const MAX_ALIVE = 32

static func wave_count(wave: int, difficulty: int) -> int:
	return clampi(4 + clampi(wave, 1, 40) * 3 + (clampi(difficulty, 0, 2) - 1) * 3, 4, 100)

static func enemy_health(wave: int, difficulty: int) -> float:
	return (28.0 + 6.0 * clampi(wave, 1, 30)) * (0.8 + 0.2 * clampi(difficulty, 0, 2))

static func spawn_interval(wave: int) -> float:
	return maxf(0.48, 1.6 - 0.08 * wave)

static func bat_damage(level: int) -> float:
	return 25.0 + 12.0 * level

static func house_cost(level: int) -> int:
	return 5 + 3 * level

static func bat_cost(level: int) -> int:
	return 4 + 3 * level
