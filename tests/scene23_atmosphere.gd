extends SceneTree
const C = preload("res://scripts/open_world/environment/ambient_conditions.gd")
var checks: int = 0
var failures: int = 0
func _initialize() -> void: call_deferred("run")
func check(ok: bool,label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+label)
func run() -> void:
	var env := Environment.new()
	var sun := DirectionalLight3D.new()
	root.add_child(sun)
	for hour in [0.0,6.0,18.0,24.0]:
		var a: Vector3 = C.sun_rotation(hour-0.001)*PI/180.0
		var b: Vector3 = C.sun_rotation(hour+0.001)*PI/180.0
		check(Basis.from_euler(a).z.angle_to(Basis.from_euler(b).z)<0.002,"continuous shadow direction")
		check(C.sun_color(hour-0.001,0).is_equal_approx(C.sun_color(hour+0.001,0)) or absf(C.sun_color(hour-0.001,0).r-C.sun_color(hour+0.001,0).r)<0.004,"continuous color")
	for hour in [0.0,6.0,8.0,12.0,17.0,18.0,23.0]:
		for previous in range(4):
			for current in range(4):
				C.apply_exterior(env,sun,hour,current,previous,0.0)
				check(is_equal_approx(env.fog_density,C.fog_density(hour,previous)),"previous endpoint")
				var start: float = sun.light_energy
				C.apply_exterior(env,sun,hour,current,previous,1.0)
				check(is_equal_approx(env.fog_density,C.fog_density(hour,current)),"current endpoint")
				var finish: float = sun.light_energy
				C.apply_exterior(env,sun,hour,current,previous,0.5)
				check(is_equal_approx(sun.light_energy,(start+finish)*0.5),"smooth light midpoint")
				check(env.fog_density>0.0 and env.fog_density<0.018 and env.ambient_light_energy>=0.25,"readable atmosphere")
	for i in range(1,21):
		var t: int = i*C.PERIOD
		var a: Vector3 = C.weather_transition(194,t)
		var b: Vector3 = C.weather_transition(194,t+8)
		var c: Vector3 = C.weather_transition(194,t+16)
		check(a.x==C.weather_at(194,t-1) and a.y==C.weather_at(194,t) and a.z==0.0,"weather boundary")
		check(is_equal_approx(b.z,0.5) and c.z==1.0,"weather blend completes")
	check(C.twilight(6.0)>C.twilight(12.0) and C.twilight(18.0)>C.twilight(22.0),"golden hour only near horizon")
	sun.free()
	print("SCENE23_ATMOSPHERE ",JSON.stringify({"checks":checks,"failures":failures}))
	quit(0 if failures==0 else 1)
