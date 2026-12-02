extends SceneTree
const Palm = preload("res://scripts/open_world/terrain/palm_mesh.gd")
const FX = preload("res://scripts/open_world/environment/visual_fx.gd")
const Conditions = preload("res://scripts/open_world/environment/ambient_conditions.gd")
var failures: int = 0
func check(ok: bool,label: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: "+label)
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var palm: ArrayMesh = Palm.build()
	check(palm.get_surface_count()==1 and palm.get_aabb().size.x>0.8,"shared tropical foliage geometry")
	for path in ["wildlife/shepherd","apocalypse/roadside_barrel","apocalypse/roadside_lamp","apocalypse/roadside_barrier"]:
		var scene = load("res://assets/models/"+path+".gltf") as PackedScene
		check(scene!=null,"imported "+path)
	var fx = FX.new()
	root.add_child(fx)
	fx.setup()
	for i in range(20): fx.burst(Vector3.ZERO,true)
	check(fx.particles.size()<=FX.MAX_PARTICLES,"impact particle budget")
	fx.step(1.0)
	check(fx.particles.is_empty() and fx.impacts.multimesh.visible_instance_count==0,"impact expiry")
	fx.free()
	check(Conditions.wetness(0)==0.0 and Conditions.wetness(3)==1.0,"weather material response")
	check(Conditions.fog_density(12.0,3)>Conditions.fog_density(12.0,0),"weather atmosphere")
	print("Open world graphics: %d failures" % failures)
	quit(0 if failures==0 else 1)
