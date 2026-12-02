extends SceneTree
const Checkpoint = preload("res://scripts/checkpoint.gd")
const Touch = preload("res://scripts/touch_controls.gd")
var checks = 0
var failures = 0
func check(value: bool,label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error("FAIL: "+label)
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var game = load("res://scenes/arena.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.checkpoint_path = "user://touch-test.cfg"
	Checkpoint.erase(game.checkpoint_path)
	game.mobile_mode = true
	game.touch_controls.set_enabled(true)
	game.start_game(1)
	await process_frame
	var touch = game.touch_controls
	touch.layout()
	check(touch.active and touch.visible,"mobile controls active")
	for key in touch.buttons:
		check(touch.safe.encloses(touch.buttons[key]),"button inside safe area: "+key)
	check(not touch.buttons.fire.intersects(touch.buttons.weapon) and not touch.buttons.fire.intersects(touch.buttons.reload),"combat buttons separate")
	check(touch.safe.has_point(touch.move_center) and touch.safe.has_point(touch.aim_center),"sticks inside safe area")
	touch.begin_touch(2,touch.move_center)
	touch.drag_touch(2,touch.move_center+Vector2(0,-touch.radius))
	touch.begin_touch(7,touch.aim_center)
	touch.drag_touch(7,touch.aim_center+Vector2(touch.radius,0))
	check(touch.move_id==2 and touch.aim_id==7,"independent fingers")
	check(touch.movement().y>0.9 and touch.aiming().x>0.9,"screen axes")
	check(touch.wants_fire(),"aim stick auto attack")
	game.update_aim()
	check(game.aim_direction.dot(game.movement_direction(Vector2.RIGHT))>0.99,"touch aim follows camera basis")
	touch.end_touch(7)
	check(game.aim_direction.dot(game.movement_direction(Vector2.RIGHT))>0.99,"release preserves last aimed heading")
	check(touch.movement().length()>0.9 and not touch.wants_fire(),"releasing aim preserves movement")
	touch.begin_touch(9,touch.buttons.fire.get_center())
	check(touch.wants_fire(),"manual attack while moving")
	touch.end_touch(9)
	check(not touch.wants_fire(),"release attack")
	touch.invoke("run")
	check(touch.sprint_latched,"sprint toggle")
	touch.invoke("dodge")
	check(game.dodge_requested,"dodge action")
	touch.invoke("menu")
	check(touch.drawer and touch.movement()==Vector2.ZERO and not touch.wants_fire(),"drawer clears held controls")
	var previous = game.companions.policy
	touch.invoke("policy")
	check(game.companions.policy!=previous,"companion policy action")
	touch.invoke("menu")
	touch.begin_touch(3,touch.move_center)
	touch.drag_touch(3,touch.move_center+Vector2(20,30))
	game.set_paused(true)
	check(not touch.active and touch.move_id==Touch.NONE and touch.movement()==Vector2.ZERO,"pause clears all touches")
	game.set_paused(false)
	check(touch.active and not touch.wants_fire(),"resume does not attack")
	Checkpoint.erase(game.checkpoint_path)
	game.queue_free()
	await process_frame
	print("Touch integration: %d checks, %d failures" % [checks,failures])
	quit(0 if failures==0 else 1)
