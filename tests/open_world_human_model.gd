extends SceneTree
const Visual = preload("res://scripts/character_visual.gd")
var failures: int = 0
var checks: int = 0
func _initialize() -> void: call_deferred("run")
func check(ok: bool,label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+label)
func run() -> void:
	for variant in [0,1]:
		var actor := Visual.new()
		root.add_child(actor)
		check(actor.configure(false,variant,false,true) and actor.realistic_human,"candidate is actually active")
		check(actor.skeleton!=null and actor.skeleton.get_bone_count()==69,"69-joint authored skeleton")
		check(actor.hand_index>=0 and actor.skeleton.get_bone_name(actor.hand_index)==&"WeaponR","authored right-hand socket")
		actor.calibrate_explorer_gait()
		check(is_finite(actor.gait_walk_reference) and actor.gait_walk_reference>0.0,"walk gait measured")
		check(is_finite(actor.gait_run_reference) and actor.gait_run_reference>0.0,"run gait measured")
		actor.animate_explorer(3.2,false,1.0/60.0)
		check(actor.animator.current_animation==actor.walk_clip,"new skeleton walk clip")
		actor.animate_explorer(5.8,true,1.0/60.0)
		check(actor.animator.current_animation==actor.run_clip,"new skeleton run clip")
		for kind in [0,1,3]:
			actor.set_weapon(kind)
			check(is_instance_valid(actor.imported_weapon),"existing melee weapon attaches")
			actor.strike(kind,0.30,0.38)
			for phase in [0.0,0.15,0.30,0.50]:
				actor.sync_melee_phase(phase,0.30,0.68)
				actor.animate(false,0.0)
				actor.skeleton.force_update_all_bone_transforms()
				actor._update_native_weapon_grip()
				var grip: Transform3D = actor.global_transform.affine_inverse()*actor.skeleton.global_transform*actor.skeleton.get_bone_global_pose(actor.hand_index)
				check(actor.imported_weapon.position.distance_to(grip.origin)<0.001,"weapon stays in right-hand grip")
				check(actor.imported_weapon.basis.z.dot(grip.basis.orthonormalized().y)>0.999,"weapon shaft follows socket axis")
		actor.free()
	var scene = load("res://scenes/open_world_exploration.tscn").instantiate()
	root.add_child(scene)
	var start: int = Time.get_ticks_msec()
	while scene.preparing and Time.get_ticks_msec()-start<90000: await process_frame
	check(not scene.preparing and scene.player_visual.realistic_human,"real playable open-world actor uses new GLB")
	check(scene.player_visual.asset_path.ends_with("explorer.glb"),"player uses explorer asset")
	scene.queue_free()
	for i in range(12): await process_frame
	print("HUMAN_MODEL ",JSON.stringify({"checks":checks,"failures":failures}))
	quit(0 if failures==0 else 1)
