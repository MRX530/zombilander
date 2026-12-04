extends SceneTree
const Visual = preload("res://scripts/character_visual.gd")
const Zombie = preload("res://scripts/open_world/population/zombie_actor.gd")
const Humans = preload("res://scripts/open_world/survivors/survivor_presenter.gd")
var checks: int = 0
var failures: int = 0
func _initialize() -> void: call_deferred("run")
func check(ok: bool,label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+label)
func run() -> void:
	var humans := Humans.new()
	root.add_child(humans)
	for variant in range(4):
		var body := humans.create_actor(variant)
		var visual: Visual = body.get_child(0)
		check(visual.realistic_human and visual.skeleton.get_bone_count()==69,"NPC uses realistic skinned rig")
		if variant==0: check(visual.asset_path.ends_with("adventurer.glb"),"variant zero no longer clones explorer player")
		check(visual.gait_calibrated and visual.gait_walk_reference>0.0 and visual.gait_run_reference>0.0,"calibrated walk and run")
		check(not visual.cloth_indices.is_empty(),"authored clothing identified")
		for i in range(visual.mesh_materials.size()):
			var expected: Color = visual.original_tints[i]*(Visual.CLOTH_TINTS[variant] if visual.cloth_indices.has(i) else Color.WHITE)
			check(visual.mesh_materials[i].albedo_color.is_equal_approx(expected),"clothing-only tint; skin preserved")
		for speed in [0.0,0.6,1.5,3.4,2.55,1.8,0.0]:
			visual.animate_world_actor(speed,0.05)
			var clip: StringName = visual.idle_clip if speed<=0.10 else (visual.run_clip if visual.gait_running else visual.walk_clip)
			check(visual.animator.current_animation==clip,"motion clip selected by speed")
			var reference: float = visual.gait_run_reference if visual.gait_running else visual.gait_walk_reference
			check(is_equal_approx(visual.animator.speed_scale,1.0 if speed<=0.10 else clampf(speed/reference,0.08,2.75)),"distance-based playback speed")
		visual.strike(0,0.3,0.4)
		visual.animate_world_actor(0.0,0.05,0.3)
		check(visual.animator.current_animation==visual.active_attack_clip and is_equal_approx(visual.attack_phase(),0.3),"attack keeps authored contact")
		visual.reset_actor_pose()
		check(visual.attack_timer==0.0 and visual.animator.current_animation==visual.idle_clip,"pool reset")
		body.free()
	humans.free()
	for variant in range(4):
		var actor := Zombie.new()
		root.add_child(actor)
		actor.setup(variant)
		var visual: Visual = actor.visual
		check(visual.realistic_infected and visual.gait_calibrated,"infected rig calibrated")
		actor.display(Vector3.ZERO,Vector2.DOWN,0.1,false)
		actor.display(Vector3(0,0,0.1),Vector2.DOWN,0.1,false)
		check(visual.animator.current_animation==visual.walk_clip and is_equal_approx(visual.gait_speed,1.0),"infected walk follows world speed")
		actor.display(Vector3(0,0,0.4),Vector2.DOWN,0.1,false)
		check(visual.animator.current_animation==visual.run_clip,"infected run follows world speed")
		actor.display(Vector3(0,0,0.4),Vector2.DOWN,0.1,false)
		check(visual.animator.current_animation==visual.idle_clip,"infected stops")
		actor.free()
	check(Visual.gait_cache.size()==6,"only six authored asset calibrations cached")
	var horde := Visual.new()
	root.add_child(horde)
	check(horde.configure(false,0) and horde.native_rig and not horde.world_gait,"horde unchanged")
	horde.free()
	print("SCENE18_ACTORS ",JSON.stringify({"checks":checks,"failures":failures,"cached_assets":Visual.gait_cache.size(),"references":str(Visual.gait_cache)}))
	quit(0 if failures==0 else 1)
