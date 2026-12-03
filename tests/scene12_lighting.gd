extends SceneTree
const Conditions = preload("res://scripts/open_world/environment/ambient_conditions.gd")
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
	for weather in range(4):
		var noon: float = 0.0
		for hour in [0.0,5.0,6.0,8.0,12.0,16.0,18.0,22.0]:
			Conditions.apply_exterior(env,sun,hour,weather)
			check(sun.light_energy>=0.0 and sun.light_energy<=1.581,"bounded sunlight")
			check(env.ambient_light_energy>=0.20 and env.ambient_light_energy<=0.50,"readable bounded ambient")
			check(env.adjustment_saturation>=0.50 and env.adjustment_saturation<=0.83,"bounded saturation")
			check(env.fog_density>0.0 and env.fog_density<0.018,"bounded fog")
			check(env.fog_light_color==env.background_color,"coherent fog and background")
			if hour==12.0: noon = sun.light_energy
			if hour==22.0: check(noon>sun.light_energy*4.0,"night is darker than day")
		Conditions.apply_exterior(env,sun,12.0,weather)
		check(is_equal_approx(env.fog_density,Conditions.fog_density(12.0,weather)),"weather drives density")
	for high in [false,true]:
		Conditions.configure_shadows(sun,high)
		check(sun.directional_shadow_blend_splits,"blended shadows")
		check(sun.directional_shadow_mode==(DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if high else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS),"quality dependent cascades")
		check(sun.directional_shadow_split_1<sun.directional_shadow_split_2 and sun.directional_shadow_split_2<sun.directional_shadow_split_3,"ordered splits")
	sun.free()
	print("SCENE12_LIGHTING ",JSON.stringify({"checks":checks,"failures":failures}))
	quit(0 if failures==0 else 1)
