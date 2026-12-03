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
	var base: Color = Color("#17252d").lerp(Color("#91a7b5"),light)
	return base.lerp(Color("#52616a"),0.25 if weather==1 else (0.56 if weather>=2 else 0.0))

static func sun_color(hour: float,weather: int) -> Color:
	var warmth: float = 1.0-smoothstep(0.08,0.65,daylight(hour))
	var color: Color = Color("#fff2d9").lerp(Color("#ffc08a"),warmth)
	if daylight(hour)<=0.0: color = Color("#859cbe")
	return color.lerp(Color("#bec8d0"),0.60 if weather>=2 else 0.0)

static func ambient_color(hour: float,weather: int) -> Color:
	var color: Color = Color("#849ab7").lerp(Color("#bccbd4"),daylight(hour))
	return color.lerp(Color("#a3afbc"),0.45 if weather>=2 else 0.0)

## Continuous directional light: long morning/evening shadows, overhead
## daylight and a soft, cool night. Presentation only, no clock changes.
static func sun_rotation(hour: float) -> Vector3:
	var t: float = clampf((hour-6.0)/12.0,0.0,1.0)
	var elevation: float = lerpf(24.0,58.0,sin(t*PI))
	if hour<6.0 or hour>18.0: return Vector3(-42.0,-125.0,0.0)
	return Vector3(-elevation,lerpf(-112.0,37.0,t),0.0)

static func wetness(weather: int) -> float:
	return [0.0,0.0,0.65,1.0][clampi(weather,0,3)]

static func fog_density(hour: float,weather: int) -> float:
	return [0.002,0.003,0.007,0.012][clampi(weather,0,3)] + 0.0015*(1.0-daylight(hour))
