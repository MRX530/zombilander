extends RefCounted
## Presentation-only weather, deterministic from saved world clock and seed.
const PERIOD: int = 150
static func weather_at(seed_value: int,seconds: int) -> int:
	var block: int = floori(float(maxi(seconds,0))/PERIOD)
	var roll: int = posmod(hash([seed_value,block,0x741ab]),100)
	return 0 if roll<57 else (1 if roll<82 else (2 if roll<95 else 3))

static func daylight(hour: float) -> float:
	return clampf(sin((hour-6.0)*PI/12.0),0.0,1.0)

static func wind(weather: int) -> float:
	return [0.50,0.90,1.25,1.90][clampi(weather,0,3)]

static func sky(hour: float,weather: int) -> Color:
	var light: float = daylight(hour)
	var base: Color = Color("#17252d").lerp(Color("#83949a"),light)
	return base.lerp(Color("#52616a"),0.25 if weather==1 else (0.56 if weather>=2 else 0.0))
