extends RefCounted
## Presentation-only weather, deterministic from saved world clock and seed.
const PERIOD: int = 150
const WEATHER_BLEND_SECONDS: float = 16.0
static func weather_at(seed_value: int,seconds: int) -> int:
	var block: int = floori(float(maxi(seconds,0))/PERIOD)
	var roll: int = posmod(hash([seed_value,block,0x741ab]),100)
	return 0 if roll<57 else (1 if roll<82 else (2 if roll<95 else 3))

## x=previous weather, y=logical weather, z=visual transition. No extra save state.
static func weather_transition(seed_value: int,seconds: int) -> Vector3:
	var now: int = maxi(seconds,0)
	var current: int = weather_at(seed_value,now)
	if now<PERIOD: return Vector3(current,current,1.0)
	var boundary: int = now-posmod(now,PERIOD)
	return Vector3(weather_at(seed_value,boundary-1),current,smoothstep(0.0,WEATHER_BLEND_SECONDS,float(now-boundary)))

static func daylight(hour: float) -> float:
	return clampf(sin((hour-6.0)*PI/12.0),0.0,1.0)

static func twilight(hour: float) -> float:
	return maxf(1.0-smoothstep(0.0,1.8,absf(hour-6.0)),1.0-smoothstep(0.0,1.8,absf(hour-18.0)))

static func wind(weather: int) -> float:
	return [0.50,0.90,1.25,1.90][clampi(weather,0,3)]

static func sky(hour: float,weather: int) -> Color:
	var light: float = daylight(hour)
	var base: Color = Color("#172330").lerp(Color("#89989e"),light)
	base = base.lerp(Color("#96735f"),twilight(hour)*0.70)
	var clouds: float = [0.0,0.25,0.53,0.69][clampi(weather,0,3)]
	return base.lerp(Color("#293742").lerp(Color("#687780"),light),clouds)

static func sun_color(hour: float,weather: int) -> Color:
	var day: float = daylight(hour)
	var warmth: float = 1.0-smoothstep(0.10,0.75,day)
	var color: Color = Color("#fff3dc").lerp(Color("#f1ae70"),warmth)
	color = Color("#819bc7").lerp(color,maxf(smoothstep(0.0,0.14,day),twilight(hour)*0.60))
	return color.lerp(Color("#bec8d0"),[0.0,0.22,0.60,0.79][clampi(weather,0,3)])

static func ambient_color(hour: float,weather: int) -> Color:
	var color: Color = Color("#8aa4c3").lerp(Color("#b8c8d0"),daylight(hour))
	return color.lerp(Color("#a3afbc"),0.45 if weather>=2 else 0.0)

## Continuous full-day direction. The low-energy night light travels back to
## the dawn position, avoiding a discontinuous shadow rotation at 06:00/18:00.
static func sun_rotation(hour: float) -> Vector3:
	var h: float = fposmod(hour,24.0)
	if h>=6.0 and h<=18.0:
		var t: float = (h-6.0)/12.0
		return Vector3(-lerpf(19.0,55.0,sin(t*PI)),lerpf(-100.0,49.0,t),0.0)
	var night: float = fposmod(h-18.0,24.0)/12.0
	return Vector3(-lerpf(19.0,42.0,sin(night*PI)),lerpf(49.0,260.0,night),0.0)

static func wetness(weather: int) -> float:
	return [0.0,0.0,0.65,1.0][clampi(weather,0,3)]

static func fog_density(hour: float,weather: int) -> float:
	return [0.0025,0.0045,0.009,0.015][clampi(weather,0,3)] + 0.0015*(1.0-daylight(hour))+0.001*twilight(hour)

## Compatibility-safe grading: one directional light, no screen-space AO or
## additional lights. Interpolate only presentation, not gameplay weather.
static func apply_exterior(env: Environment,sun: DirectionalLight3D,hour: float,weather: int,previous: int = -1,blend: float = 1.0) -> void:
	if previous<0: previous = weather
	var t: float = clampf(blend,0.0,1.0)
	var day: float = daylight(hour)
	var dusk: float = twilight(hour)
	var attenuation: Array[float] = [1.0,0.82,0.60,0.42]
	var transmission: float = lerpf(attenuation[clampi(previous,0,3)],attenuation[clampi(weather,0,3)],t)
	sun.rotation_degrees = sun_rotation(hour)
	sun.light_color = sun_color(hour,previous).lerp(sun_color(hour,weather),t)
	sun.light_energy = (lerpf(0.19,1.48,pow(day,0.82))+0.11*dusk)*transmission
	env.ambient_light_color = ambient_color(hour,previous).lerp(ambient_color(hour,weather),t)
	env.ambient_light_energy = lerpf(0.38,0.41,day)*lerpf(1.10,0.84,transmission)
	env.background_color = sky(hour,previous).lerp(sky(hour,weather),t)
	env.fog_light_color = env.background_color
	env.fog_density = lerpf(fog_density(hour,previous),fog_density(hour,weather),t)
	env.adjustment_brightness = lerpf(1.06,1.0,day)
	env.adjustment_contrast = lerpf(1.07,1.13,day)
	env.adjustment_saturation = lerpf(0.66,0.76,day)*lerpf(0.90,1.0,transmission)

static func configure_shadows(sun: DirectionalLight3D,high: bool) -> void:
	# More resolution near the player, with blended cascade boundaries.
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if high else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_split_1 = 0.16
	sun.directional_shadow_split_2 = 0.38
	sun.directional_shadow_split_3 = 0.68
	sun.directional_shadow_blend_splits = true
	sun.shadow_bias = 0.035
	sun.shadow_normal_bias = 1.25
