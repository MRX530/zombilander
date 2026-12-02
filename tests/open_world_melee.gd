extends SceneTree
const Melee = preload("res://scripts/open_world/population/player_melee.gd")
var failures: int = 0
func check(ok: bool,label: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: "+label)
func _initialize() -> void:
	var m = Melee.new()
	check(m.begin(Vector2.RIGHT,30.0),"start committed swing")
	check(not m.advance(0.15),"no early contact")
	check(not m.begin(Vector2.LEFT,45.0) and m.direction==Vector2.RIGHT,"lock direction and prevent repeated starts")
	check(m.advance(0.16),"single contact crosses windup")
	check(not m.advance(0.10),"no repeated contact")
	check(m.active(),"recovery remains active")
	check(not m.advance(1.0) and not m.active(),"recovery finishes")
	check(m.begin(Vector2.LEFT,45.0),"next swing available")
	m.cancel()
	check(not m.advance(1.0),"cancel prevents damage")
	check(m.begin(Vector2.UP,30.0) and m.advance(2.0),"long frame still hits once")
	check(not m.advance(2.0),"long frame does not double hit")
	print("Open world melee: %d failures" % failures)
	quit(0 if failures==0 else 1)
