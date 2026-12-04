extends SceneTree
const Visual = preload("res://scripts/character_visual.gd")
var failures = 0
func check(ok: bool,label: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: "+label)
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	for kind in [0,1,2,3,5,6]:
		var actor = Visual.new()
		root.add_child(actor)
		check(actor.configure(true,kind) and actor.native_rig,"zombie imported %d"%kind)
		check(actor.skeleton!=null and actor.walk_clip!=&"" and actor.attack_clip!=&"" and actor.death_clip!=&"","zombie animated")
		actor.queue_free()
	if OS.get_environment("REQUIRE_INFECTED_ASSETS")=="1":
		for kind in range(4):
			var infected = Visual.new()
			root.add_child(infected)
			check(infected.configure(true,kind,true) and infected.realistic_infected,"realistic infected imported %d"%kind)
			check(infected.skeleton!=null and infected.idle_clip!=&"" and infected.walk_clip!=&"" and infected.run_clip!=&"" and infected.attack_clip!=&"" and infected.hurt_clip!=&"" and infected.death_clip!=&"","complete infected rig and clips")
			var textured: bool = false
			for mat in infected.mesh_materials: textured = textured or mat.albedo_texture!=null
			check(textured,"original baked texture imported")
			infected.animate(true,0.1,1.0)
			infected.strike(0,0.4,1.0)
			infected.animate(false,0.1)
			check(infected.begin_death(),"infected death animation")
			infected.queue_free()
	for kind in range(4):
		var actor = Visual.new()
		root.add_child(actor)
		check(actor.configure(false,kind) and actor.native_rig,"survivor imported %d"%kind)
		check(actor.skeleton!=null and actor.walk_clip!=&"" and actor.weapon_clips[0]!=&"","survivor animated")
		check(actor.hand_index>=0 and actor.skeleton.get_bone_name(actor.hand_index)==&"Middle1.L","authored left grip")
		if kind==0:
			actor.calibrate_explorer_gait()
			actor.animate_explorer(3.2,false,1.0/60.0)
			check(actor.animator.current_animation==actor.walk_clip,"walk clip explicitly selected")
			actor.animate_explorer(5.8,true,1.0/60.0)
			check(actor.animator.current_animation==actor.run_clip and actor.gait_running,"sprint uses authored run clip")
			actor.animate_explorer(0.0,false,1.0/60.0)
			check(actor.animator.current_animation==actor.idle_clip,"actual stop returns to idle")
			actor.set_illustrated_player(true)
			var outlined: bool = false
			for mat in actor.mesh_materials: outlined = outlined or mat.next_pass is ShaderMaterial
			check(outlined,"selective player ink pass")
			actor.set_illustrated_player(false)
			for mat in actor.mesh_materials: check(mat.next_pass==null,"low quality removes ink pass")
		actor.strike(0)
		actor.react_hit()
		actor.react_dodge()
		actor.set_frozen(true)
		actor.reset_actor_pose()
		check(not actor.frozen and actor.attack_timer==0.0 and actor.hit_timer==0.0 and actor.dodge_timer==0.0,"pooled actor resets transient pose")
		for weapon in [0,1,3]:
			actor.set_weapon(weapon)
			check(is_instance_valid(actor.imported_weapon),"imported melee weapon %d"%weapon)
			if not is_instance_valid(actor.imported_weapon): continue
			check(actor.imported_weapon.get_child(0).position.is_zero_approx(),"asset retains grip origin")
			actor.strike(weapon,0.3,0.38)
			for phase in [0.0,0.15,0.30,0.50]:
				actor.sync_melee_phase(phase,0.3,0.68)
				actor.animate(false,0.0)
				var bone: Transform3D = actor.global_transform.affine_inverse()*actor.skeleton.global_transform*actor.skeleton.get_bone_global_pose(actor.hand_index)
				var expected: Vector3 = bone*Visual.NATIVE_GRIP_OFFSET
				var expected_axis: Vector3 = (bone.basis.orthonormalized()*Basis(Visual.NATIVE_GRIP_ROTATION.normalized())).z
				check(actor.imported_weapon.position.distance_to(expected)<0.001,"grip follows pose")
				check(actor.imported_weapon.basis.z.dot(expected_axis)>0.999,"shaft follows authored rotation")
		actor.queue_free()
	await process_frame
	print("Apocalypse assets: ",failures," failures")
	quit(0 if failures==0 else 1)
