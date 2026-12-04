extends SceneTree
const Actor = preload("res://scripts/open_world/population/zombie_actor.gd")
const FX = preload("res://scripts/open_world/environment/visual_fx.gd")
const Presenter = preload("res://scripts/open_world/population/zombie_presenter.gd")
var checks: int = 0
var failures: int = 0
func _initialize() -> void: call_deferred("run")
func check(ok: bool,label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+label)
func run() -> void:
	var presenter := Presenter.new()
	root.add_child(presenter)
	for variant in range(4):
		var actor := presenter.create_actor(variant)
		actor.display(Vector3(2,0,3),Vector2.DOWN,0.016,false)
		var before: Vector3 = actor.position
		actor.impact(Vector3.RIGHT)
		actor.step_response(Actor.RECOIL_TIME*0.5)
		check(is_equal_approx((actor.global_basis*actor.visual.position).x,0.20),"directional recoil")
		check(actor.position==before,"authoritative position unchanged")
		actor.step_response(Actor.RECOIL_TIME)
		check(actor.visual.position.is_zero_approx(),"recoil recovers")
		var duration: float = actor.begin_retirement()
		check(duration>=2.15 and duration<=4.2,"bounded death duration")
		actor.step_response(0.8)
		if actor.fallback_fall: check(absf(actor.visual.rotation.x)>1.4,"fallback collapse")
		presenter.recycle(actor)
		check(not actor.falling and actor.visual.position.is_zero_approx(),"pool clears reaction")
		actor.display(before,Vector2.DOWN,0.016,false)
		check(absf(actor.visual.rotation.x)<0.01,"reused actor stands")
		actor.free()
	presenter.pool.clear()
	for i in range(6):
		var actor := presenter.create_actor(0)
		presenter.retire(str(i),actor)
	check(presenter.dying.size()==Presenter.MAX_DYING,"corpse cap")
	check(presenter.pool.size()==2,"oldest corpses recycled")
	var corpse: Node3D = presenter.dying["5"].node
	presenter.recenter_deaths(Vector2(32,0))
	check(is_equal_approx(corpse.position.x,-32.0),"corpse follows origin shift")
	var fx := FX.new()
	root.add_child(fx)
	fx.setup()
	fx.burst(Vector3.UP,true,Vector3.RIGHT,true)
	check(fx.particles.size()==16,"heavy hit response")
	for item in fx.particles: check(item.v.x>0.0,"directional particle")
	for i in range(12): fx.burst(Vector3.UP,true,Vector3.RIGHT,true)
	check(fx.particles.size()==FX.MAX_PARTICLES,"particle cap")
	fx.step(1.0)
	check(fx.particles.is_empty(),"effects expire")
	fx.set_quality(0.0)
	fx.burst(Vector3.UP,true,Vector3.RIGHT,true)
	check(fx.particles.is_empty(),"quality disables effects")
	fx.free()
	presenter.free()
	print("SCENE20_RESPONSE ",JSON.stringify({"checks":checks,"failures":failures}))
	quit(0 if failures==0 else 1)
