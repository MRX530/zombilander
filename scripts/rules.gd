extends RefCounted

const MAX_ALIVE = 32
const TRAP_DAMAGE = 38.0
const LEVEL_COUNTS = [7,10,13,16,19,22,25,28,31,34]

static func wave_count(wave: int, difficulty: int) -> int:
	var base = LEVEL_COUNTS[clampi(wave,1,10)-1] if wave<=10 else 34+clampi(wave-10,0,33)*2
	return clampi(base+(clampi(difficulty,0,2)-1)*3,4,100)

static func enemy_health(wave: int, difficulty: int) -> float:
	return (28.0 + 6.0 * clampi(wave, 1, 30)) * (0.8 + 0.2 * clampi(difficulty, 0, 2))

static func spawn_interval(wave: int) -> float:
	return maxf(0.48, 1.6 - 0.08 * wave)

static func bat_damage(level: int) -> float:
	return 35.0 + 13.0 * level

static func house_cost(level: int) -> int:
	return 5 + 3 * level

static func bat_cost(level: int) -> int:
	return 4 + 3 * level

static func day_duration(wave: int) -> float:
	return 90.0 if wave == 1 else 80.0

static func attack_interval(level: int) -> float:
	return maxf(0.40,0.65-0.035*level)

static func stamina_after(current: float, sprint: bool, delta: float) -> float:
	return clampf(current + (-26.0 if sprint else 19.0)*maxf(delta,0.0),0.0,100.0)

static func enemy_kind(wave: int, roll: float) -> int:
	if wave>=7 and roll>0.90: return 6
	if wave>=6 and roll>0.77 and roll<=0.90: return 5
	if wave >= 4 and roll < 0.18:
		return 2
	if wave >= 2 and roll < 0.40:
		return 1
	return 0

static func kind_name(kind: int) -> String:
	if kind==5 or kind==6: return "GRITÓN" if kind==5 else "TÓXICO"
	return "SAQUEADOR" if kind == 4 else "COLOSO" if kind == 3 else ("CORREDOR" if kind == 1 else ("BRUTO" if kind == 2 else "ZOMBI"))

static func kind_health(kind: int) -> float:
	if kind==5 or kind==6: return 0.95 if kind==5 else 1.45
	return 1.35 if kind == 4 else 5.2 if kind == 3 else (0.72 if kind == 1 else (1.85 if kind == 2 else 1.0))

static func kind_speed(kind: int) -> float:
	if kind==5 or kind==6: return 1.1 if kind==5 else 0.88
	return 1.25 if kind == 4 else 0.66 if kind == 3 else (1.55 if kind == 1 else (0.68 if kind == 2 else 1.0))

static func kind_damage(kind: int) -> float:
	if kind==5 or kind==6: return 0.85 if kind==5 else 1.15
	return 1.35 if kind == 4 else 2.4 if kind == 3 else (0.80 if kind == 1 else (1.65 if kind == 2 else 1.0))

static func enemy_windup(kind: int) -> float:
	if kind==5 or kind==6: return 0.45 if kind==5 else 0.65
	return 0.40 if kind == 4 else 0.8 if kind == 3 else (0.24 if kind == 1 else (0.52 if kind == 2 else 0.35))

static func enemy_attack_interval(kind: int) -> float:
	if kind==5 or kind==6: return 1.25 if kind==5 else 1.7
	return 1.1 if kind == 4 else 2.0 if kind == 3 else (0.90 if kind == 1 else (1.65 if kind == 2 else 1.25))
