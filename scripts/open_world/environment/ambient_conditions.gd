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
	var base: Color = Color("#141c28").lerp(Color("#87939a"),light)
	return base.lerp(Color("#505d65"),0.25 if weather==1 else (0.56 if weather>=2 else 0.0))

static func sun_color(hour: float,weather: int) -> Color:
	var warmth: float = 1.0-smoothstep(0.08,0.65,daylight(hour))
	var color: Color = Color("#fff0d4").lerp(Color("#efae73"),warmth)
	if daylight(hour)<=0.0: color = Color("#859cbe")
	return color.lerp(Color("#bec8d0"),0.60 if weather>=2 else 0.0)

static func ambient_color(hour: float,weather: int) -> Color:
	var color: Color = Color("#7891b5").lerp(Color("#b0c1d0"),daylight(hour))
	return color.lerp(Color("#a3afbc"),0.45 if weather>=2 else 0.0)

## Continuous directional light: long morning/evening shadows, overhead
## daylight and a soft, cool night. Presentation only, no clock changes.
static func sun_rotation(hour: float) -> Vector3:
	var t: float = clampf((hour-6.0)/12.0,0.0,1.0)
	var elevation: float = lerpf(19.0,49.0,sin(t*PI))
	if hour<6.0 or hour>18.0: return Vector3(-42.0,-125.0,0.0)
	return Vector3(-elevation,lerpf(-100.0,49.0,t),0.0)

static func wetness(weather: int) -> float:
	return [0.0,0.0,0.65,1.0][clampi(weather,0,3)]

static func fog_density(hour: float,weather: int) -> float:
	return [0.003,0.0045,0.009,0.015][clampi(weather,0,3)] + 0.0015*(1.0-daylight(hour))

## Filmic exterior lighting, designed for the GL Compatibility renderer.
## No screen-space AO, additional dynamic lights or gameplay visibility changes.
static func apply_exterior(env: Environment,sun: DirectionalLight3D,hour: float,weather: int) -> void:
	var day: float = daylight(hour)
	var attenuation: float = [1.0,0.82,0.60,0.42][clampi(weather,0,3)]
	sun.rotation_degrees = sun_rotation(hour)
	sun.light_color = sun_color(hour,weather)
	sun.light_energy = lerpf(0.14,1.58,day)*attenuation
	env.ambient_light_color = ambient_color(hour,weather)
	# Maintain a readable fill in overcast weather rather than crushing shadows.
	env.ambient_light_energy = lerpf(0.29,0.43,day)*lerpf(1.10,0.82,attenuation)
	env.background_color = sky(hour,weather)
	env.fog_light_color = env.background_color
	env.fog_density = fog_density(hour,weather)
	env.adjustment_brightness = 1.02
	env.adjustment_contrast = 1.10
	env.adjustment_saturation = lerpf(0.68,0.82,day)*lerpf(0.90,1.0,attenuation)

static func configure_shadows(sun: DirectionalLight3D,high: bool) -> void:
	# More resolution near the player, with blended cascade boundaries.
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if high else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_split_1 = 0.16
	sun.directional_shadow_split_2 = 0.38
	sun.directional_shadow_split_3 = 0.68
	sun.directional_shadow_blend_splits = true
	sun.shadow_bias = 0.035
	sun.shadow_normal_bias = 1.25
