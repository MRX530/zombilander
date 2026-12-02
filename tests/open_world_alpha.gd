extends SceneTree
const Touch = preload("res://scripts/open_world/exploration_touch.gd")
var failures: int = 0
func check(ok: bool,message: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: "+message)
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	check(ProjectSettings.get_setting("application/run/main_scene")=="res://scenes/main_menu.tscn","launcher default")
	var menu = load("res://scenes/main_menu.tscn").instantiate()
	root.add_child(menu)
	check(menu.feedback!=null,"launcher ready")
	menu.free()
	var scene = load("res://scenes/open_world_exploration.tscn").instantiate()
	root.add_child(scene)
	scene.set_physics_process(false)
	check(scene.player_visual!=null and scene.touch!=null,"player model and touch adapter")
	var t: Touch = scene.touch
	t.set_active(true)
	check(t.begin(1,t.move_center+Vector2(t.radius,0)),"move touch captured")
	check(t.begin(2,t.aim_center+Vector2(0,-t.radius)),"simultaneous aim")
	check(t.move_axis.x>0.9 and t.aim_axis.y<-0.9,"independent sticks")
	check(Touch.world_axis(Vector2.RIGHT).dot(Vector3(-1,0,1))>0.9,"screen right mapping")
	t.end(1)
	check(t.move_axis==Vector2.ZERO and t.aim_axis.length()>0.9,"independent release")
	t.set_active(false)
	check(t.aim_axis==Vector2.ZERO and t.move_id==Touch.NONE,"clear disabled input")
	scene.free()
	print("OW10 alpha integration failures: ",failures)
	quit(0 if failures==0 else 1)
