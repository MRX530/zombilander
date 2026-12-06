extends Node3D

var animator: AnimationPlayer
var idle_clip: StringName
var walk_clip: StringName
var attack_clip: StringName
var model: Node3D
var attack_timer: float = 0.0
var cycle: float = 0.0
var zombie: bool = false
var bat: MeshInstance3D
var weapon_prop: Node3D
var run_clip: StringName
var hit_timer: float = 0.0
var dodge_timer: float = 0.0
var blend: float = 0.0
var variant: int = 0
var mesh_materials: Array[StandardMaterial3D] = []
var original_tints: Array[Color] = []
var skeleton: Skeleton3D
var hand_index: int = -1
var weapon_kind: int = 0
var enemy_kind: int = 0
var attack_duration: float = 0.32
var contact_time: float = 0.10
var attack_style: int = 0
var attack_alternate: bool = false
var reload_fraction: float = -1.0
var frozen: bool = false
var hurt_clip: StringName
var dodge_clip: StringName
var reload_clip: StringName
var death_clip: StringName
var weapon_clips: Array[StringName] = [&"", &"", &""]
var active_attack_clip: StringName
var asset_path: String = ""
var native_rig: bool = false
var realistic_infected: bool = false
var realistic_human: bool = false
const INFECTED_NAMES: Array[String] = ["gent","cop","punk","convict"]
var illustrated_player: bool = false
var explorer_gait: bool = false
var gait_speed: float = 0.0
var gait_running: bool = false
var gait_walk_reference: float = 2.0
var gait_run_reference: float = 4.0
var gait_calibrated: bool = false
var world_gait: bool = false
var cloth_indices: Array[int] = []
static var gait_cache: Dictionary = {}
const CLOTH_TINTS = [Color.WHITE,Color("#a6b5a3"),Color("#b4a08c"),Color("#91a1b4")]
static var ink_pass: ShaderMaterial
var animation_debt: float = 0.0
var imported_weapon: Node3D
# Authored WoodenBat_Saw attachment relative to Middle1.L in matt.gltf.
# Standalone melee meshes use the same +Z shaft and grip-local origin.
const NATIVE_GRIP_OFFSET = Vector3(0.01157086,0.10461412,-0.04577640)
const NATIVE_GRIP_ROTATION = Quaternion(0.43331832,0.55688697,0.43980914,0.55558991)

func configure(is_zombie: bool,variant_id: int = 0,realistic: bool = false,human_model: bool = false) -> bool:
	zombie = is_zombie
	var asset_name = ["walker","walker","heavy","heavy","walker","mutant","mutant"][clampi(variant_id,0,6)] if zombie else ["matt","shaun","sam","lis"][posmod(variant_id,4)]
	var preferred = "res://assets/models/apocalypse/"+asset_name+".gltf"
	var path = preferred if ResourceLoader.exists(preferred) else ("res://assets/models/zombie.glb" if zombie else "res://assets/models/survivor.glb")
	if is_zombie and realistic:
		var candidate: String = "res://assets/models/infected_ccby/zombie_"+INFECTED_NAMES[posmod(variant_id,4)]+".glb"
		if ResourceLoader.exists(candidate):
			path = candidate
			realistic_infected = true
	if not zombie and human_model:
		var candidate: String = "res://assets/models/scene07_candidates/"+("explorer" if posmod(variant_id,2)==0 else "adventurer")+".glb"
		if ResourceLoader.exists(candidate):
			path = candidate
			realistic_human = true
	asset_path = path
	native_rig = path==preferred
	if not ResourceLoader.exists(path):
		push_error("Missing character model: " + path + ". Run tools/fetch_assets.py first.")
		return false
	var scene = load(path) as PackedScene
	if scene == null:
		return false
	model = scene.instantiate() as Node3D
	if model == null:
		return false
	add_child(model)
	if native_rig and not zombie:
		for part in model.find_children("*","MeshInstance3D",true,false):
			var part_name = String(part.name).to_lower()
			for key in ["knife","woodenbat","guitar","spear","axe","pistol","rifle","shotgun","smg"]:
				if part_name.contains(key): part.hide()
	# Normalize visual bounds independently from the gameplay body.
	var bounds = AABB()
	var found = false
	for item in model.find_children("*", "MeshInstance3D", true, false):
		var mesh = item as MeshInstance3D
		if mesh.mesh == null or not mesh.visible:
			continue
		var local_bounds = model.global_transform.affine_inverse() * mesh.global_transform * mesh.get_aabb()
		bounds = bounds.merge(local_bounds) if found else local_bounds
		found = true
	if found and bounds.size.y > 0.01:
		var factor = 1.75 / bounds.size.y
		model.scale *= factor
		model.position = -Vector3(bounds.get_center().x, bounds.position.y, bounds.get_center().z) * factor
	# glTF characters typically face +Z; gameplay faces -Z.
	rotation.y = PI
	var players = model.find_children("*", "AnimationPlayer", true, false)
	if not players.is_empty():
		animator = players[0] as AnimationPlayer
		idle_clip = find_clip(["idle", "stand"])
		walk_clip = find_clip(["walk", "move", "run"])
		run_clip = find_clip(["run","sprint"])
		attack_clip = find_clip(["attack", "melee", "punch", "bite"])
		hurt_clip = find_clip(["hitreact","hit_react","hurt","damage","hit"])
		dodge_clip = find_clip(["dodge","roll"])
		reload_clip = find_clip(["reload"])
		death_clip = find_clip(["death","die","dead","fall"] if realistic_human else ["death","die","dead"])
		weapon_clips = [find_clip(["slash","bat","swing","melee"]),find_clip(["slash","axe","chop"]),find_clip(["shoot","fire","crossbow"])]
		if native_rig and zombie: attack_clip = find_clip(["punch","idle_attack"])
		for clip_name in [idle_clip, walk_clip, run_clip]:
			if clip_name != &"":
				animator.get_animation(clip_name).loop_mode = Animation.LOOP_LINEAR
	for item in model.find_children("*","MeshInstance3D",true,false):
		var piece = item as MeshInstance3D
		if piece.mesh==null: continue
		for i in range(piece.mesh.get_surface_count()):
			var original = piece.get_active_material(i)
			if original is StandardMaterial3D:
				var material = original.duplicate() as StandardMaterial3D
				material.roughness = 0.92 if zombie else 0.82
				material.metallic = 0.0
				if realistic_infected:
					material.albedo_color = Color.WHITE
					material.vertex_color_use_as_albedo = false
					material.metallic_specular = 0.12
				piece.set_surface_override_material(i,material)
				if realistic_human:
					var label: String = original.resource_name.to_lower()
					for word in ["cargo", "singlet", "tank top", "backpack", "pouches"]:
						if label.contains(word):
							cloth_indices.append(mesh_materials.size())
							break
				mesh_materials.append(material)
				original_tints.append(material.albedo_color)
	var bones = model.find_children("*","Skeleton3D",true,false)
	if not bones.is_empty():
		skeleton = bones[0] as Skeleton3D
		for i in range(skeleton.get_bone_count()):
			var bone_name = skeleton.get_bone_name(i).to_lower()
			if "hand" in bone_name and ("right" in bone_name or bone_name.ends_with(".r") or bone_name.ends_with("_r")) and not "finger" in bone_name:
				hand_index = i
				break
		if realistic_human:
			var socket: int = skeleton.find_bone("WeaponR")
			if socket>=0:
				hand_index = socket
				skeleton.skeleton_updated.connect(_update_native_weapon_grip)
		if native_rig and not zombie:
			# The pack authors its held props and Slash/Stab clips for the left grip.
			var authored_grip: int = skeleton.find_bone("Middle1.L")
			if authored_grip>=0:
				hand_index = authored_grip
				skeleton.skeleton_updated.connect(_update_native_weapon_grip)
	set_variant(variant_id if not zombie else 4+variant_id%4)
	if not zombie:
		bat = MeshInstance3D.new()
		var cylinder = CylinderMesh.new()
		cylinder.top_radius = 0.045
		cylinder.bottom_radius = 0.075
		cylinder.height = 0.8
		bat.mesh = cylinder
		var mat = StandardMaterial3D.new()
		mat.albedo_color = Color("#765338")
		bat.material_override = mat
		add_child(bat)
		bat.position = Vector3(-0.48, 0.85, 0.28)
		bat.rotation.x = 0.8
		set_weapon(0)
	return true

func set_variant(index: int) -> void:
	variant = index
	var tints = [Color("#c6c8bb"),Color("#b1c4b1"),Color("#c8b5a1"),Color("#a9b9c7"),Color("#a3b09b"),Color("#c0b2a0"),Color("#8eaaa1"),Color("#ae9a92")]
	var tint: Color = Color.WHITE if realistic_infected or realistic_human else tints[posmod(index,tints.size())]
	for i in range(mesh_materials.size()):
		var clothing: Color = CLOTH_TINTS[posmod(index,4)] if realistic_human and cloth_indices.has(i) else tint
		mesh_materials[i].albedo_color = original_tints[i]*clothing

## Shared open-world NPC asset selection; horde models remain unchanged.
func configure_world_human(index: int) -> bool:
	if not configure(false,1 if posmod(index,4)==0 else index,false,true): return false
	set_variant(index)
	calibrate_explorer_gait()
	return true

## Open-world player only. Existing skinning, animation and grip transforms
## are unchanged. Do not duplicate NPC render passes or shared source materials.
func set_illustrated_player(enabled: bool) -> void:
	enabled = enabled and not realistic_human
	illustrated_player = enabled
	if ink_pass==null and enabled:
		ink_pass = ShaderMaterial.new()
		ink_pass.shader = preload("res://shaders/open_world_actor_outline.gdshader")
	for mat in mesh_materials:
		mat.next_pass = ink_pass if enabled and mat.transparency==BaseMaterial3D.TRANSPARENCY_DISABLED else null
		mat.rim_enabled = enabled
		mat.rim = 0.22
		mat.rim_tint = 0.30
	if is_instance_valid(imported_weapon): style_held_prop(imported_weapon,enabled)

func style_held_prop(prop: Node3D,enabled: bool) -> void:
	for child in prop.find_children("*","MeshInstance3D",true,false):
		var part = child as MeshInstance3D
		if part.mesh==null: continue
		for i in range(part.mesh.get_surface_count()):
			var original = part.get_active_material(i)
			if original is StandardMaterial3D and original.transparency==BaseMaterial3D.TRANSPARENCY_DISABLED:
				var styled = original.duplicate() as StandardMaterial3D
				styled.next_pass = ink_pass if enabled else null
				part.set_surface_override_material(i,styled)

## Measure the authored foot excursion in normalized metres, once per player.
## Two stance lengths per gait cycle estimate the in-place clip's travel.
## This does not alter skeleton tracks, grip or animation contact timing.
func calibrate_explorer_gait() -> void:
	if gait_calibrated: return
	gait_calibrated = true
	if animator==null or skeleton==null: return
	# All instances of an imported asset share the same normalized rig.
	# Cache only measured scalar references, never mutable skeleton state.
	if gait_cache.has(asset_path):
		var cached: Vector2 = gait_cache[asset_path]
		gait_walk_reference = cached.x
		gait_run_reference = cached.y
	else:
		gait_walk_reference = measure_gait(walk_clip,2.0)
		gait_run_reference = measure_gait(run_clip,4.0)
		gait_cache[asset_path] = Vector2(gait_walk_reference,gait_run_reference)
	if idle_clip!=&"":
		animator.stop()
		animator.speed_scale = 1.0
		animator.play(idle_clip)
		animator.advance(0.0)
	_update_native_weapon_grip()

func measure_gait(clip: StringName,fallback: float) -> float:
	if clip==&"" or not animator.has_animation(clip): return fallback
	var feet: Array[int] = [skeleton.find_bone("Foot.L"),skeleton.find_bone("Foot.R")]
	if realistic_human:
		feet.assign([skeleton.find_bone("LeftFoot"),skeleton.find_bone("RightFoot")])
	if feet[0]<0 or feet[1]<0: return fallback
	var duration: float = animator.get_animation(clip).length
	if duration<0.1: return fallback
	var minimum: Array[float] = [INF,INF]
	var maximum: Array[float] = [-INF,-INF]
	animator.play(clip,0.0)
	animator.advance(0.0)
	var rig_to_actor: Transform3D = global_transform.affine_inverse()*skeleton.global_transform
	for sample in range(25):
		animator.seek(duration*float(sample)/25.0,true)
		skeleton.force_update_all_bone_transforms()
		for i in range(2):
			var foot: Vector3 = rig_to_actor*skeleton.get_bone_global_pose(feet[i]).origin
			minimum[i] = minf(minimum[i],foot.z)
			maximum[i] = maxf(maximum[i],foot.z)
	var stride: float = (maximum[0]-minimum[0])+(maximum[1]-minimum[1])
	if not is_finite(stride) or stride<0.10: return fallback
	return clampf(stride/duration,0.7,7.5)

func animate_explorer(actual_speed: float,sprinting: bool,delta: float,committed_elapsed: float = -1.0) -> void:
	explorer_gait = true
	gait_speed = maxf(0.0,actual_speed)
	# Hysteresis keeps a sprint at a stable clip while accelerating/braking.
	gait_running = sprinting and gait_speed>(2.5 if gait_running else 3.35) or (gait_running and gait_speed>3.5)
	animate(gait_speed>0.10,delta,clampf(gait_speed/3.2,0.1,1.8),committed_elapsed)

## Actual planar movement in metres per second, not an arbitrary gait rate.
## Small dead zone and hysteresis avoid idle/walk/run flicker near thresholds.
func animate_world_actor(actual_speed: float,delta: float,committed_elapsed: float = -1.0) -> void:
	world_gait = true
	explorer_gait = true
	gait_speed = clampf(actual_speed,0.0,6.5)
	var threshold: float = 2.2 if zombie else 2.7
	gait_running = gait_speed>(threshold-0.35 if gait_running else threshold)
	animate(gait_speed>0.10,delta,clampf(gait_speed/3.2,0.1,1.8),committed_elapsed)

func react_hit() -> void:
	hit_timer = 0.18

func react_dodge() -> void:
	dodge_timer = 0.24

func find_clip(terms: Array) -> StringName:
	for term in terms:
		for key in animator.get_animation_list():
			if String(key).to_lower()==term: return key
	for term in terms:
		for key in animator.get_animation_list():
			if String(key).to_lower().contains(term):
				return key
	return &""

func set_enemy_kind(kind: int) -> void:
	enemy_kind = kind

func set_reload(clock: float) -> void:
	reload_fraction = clampf(1.0-clock/1.25,0.0,1.0) if clock>0.0 else -1.0

func attack_phase() -> float:
	return clampf(attack_duration-attack_timer,0.0,attack_duration)

func attack_pose() -> float:
	if attack_timer<=0.0: return 0.0
	var elapsed = attack_phase()
	if contact_time>0.001 and elapsed<contact_time:
		return -0.6*smoothstep(0.0,contact_time,elapsed)
	var fraction = clampf((elapsed-contact_time)/maxf(0.001,attack_duration-contact_time),0.0,1.0)
	return 1.0-smoothstep(0.0,1.0,fraction)

func animate(moving: bool, delta: float, pace: float = 1.0, committed_elapsed: float = -1.0) -> void:
	if model==null or frozen: return
	cycle += delta*(9.0*pace if moving else 2.0)
	attack_timer = maxf(0.0,attack_duration-committed_elapsed) if committed_elapsed>=0.0 else maxf(0.0,attack_timer-delta)
	hit_timer = maxf(0.0,hit_timer-delta)
	dodge_timer = maxf(0.0,dodge_timer-delta)
	blend = lerpf(blend,1.0 if moving else 0.0,1.0-exp(-14.0*delta))
	var clip = walk_clip if moving else idle_clip
	var speed = clampf(pace,0.35,1.8) if moving else 1.0
	if explorer_gait and moving:
		if gait_running and run_clip!=&"": clip = run_clip
		var reference: float = gait_run_reference if clip==run_clip and run_clip!=&"" else gait_walk_reference
		speed = clampf(gait_speed/maxf(reference,0.1),0.08,2.75)
	elif moving and pace>1.25 and run_clip!=&"": clip = run_clip
	if animator!=null:
		if attack_timer>0.0 and active_attack_clip!=&"":
			clip = active_attack_clip
			speed = animator.get_animation(clip).length/maxf(0.1,attack_duration)
		elif dodge_timer>0.0 and dodge_clip!=&"":
			clip = dodge_clip
			speed = animator.get_animation(clip).length/0.24
		elif hit_timer>0.0 and hurt_clip!=&"":
			clip = hurt_clip
			speed = animator.get_animation(clip).length/0.18
		elif reload_fraction>=0.0 and reload_clip!=&"":
			clip = reload_clip
			speed = animator.get_animation(clip).length/1.25
		if clip!=&"":
			if animator.current_animation!=clip:
				# Maintain cycle phase across locomotion transitions; actions still
				# start from their authored first frame and retain contact timing.
				var previous: StringName = animator.current_animation
				var previous_gait: bool = previous==walk_clip or previous==run_clip
				var next_gait: bool = clip==walk_clip or clip==run_clip
				var phase: float = 0.0
				if explorer_gait and previous_gait and next_gait and animator.has_animation(previous):
					phase = animator.current_animation_position/maxf(0.001,animator.get_animation(previous).length)
				animator.play(clip,0.12 if explorer_gait else 0.08)
				if explorer_gait and previous_gait and next_gait:
					animator.seek(fposmod(phase,1.0)*animator.get_animation(clip).length,true)
			animator.speed_scale = speed
	var swing = attack_pose()
	var alternate = -1.0 if attack_alternate else 1.0
	var lean = (0.12 if zombie else (0.16 if explorer_gait and gait_running else 0.04))*blend
	var roll = sin(cycle)*blend*(0.035 if zombie else 0.012)
	if explorer_gait and moving and attack_timer<=0.0 and animator!=null and animator.current_animation in [walk_clip,run_clip]:
		var phase: float = animator.current_animation_position/maxf(0.001,animator.current_animation_length)
		roll = sin(phase*TAU)*blend*(0.027 if gait_running else 0.014)
	# Authored NPC clips already contain body lean and sway; excessive
	# whole-body rotation moves the planted feet off the ground.
	if world_gait:
		lean *= 0.30
		roll *= 0.30
	var twist = 0.0
	if zombie:
		if enemy_kind==1: lean += 0.16*blend
		if enemy_kind in [2,3]: roll *= 1.5
		lean += swing*(0.42 if attack_style==5 else 0.26)
		twist = swing*0.40 if attack_style==4 else 0.0
	else:
		match attack_style:
			0: twist = swing*0.42*alternate; roll += swing*0.10*alternate
			1: lean += swing*0.30; twist = swing*0.12
			2: lean -= swing*0.10
			3: lean += swing*0.25; twist = swing*0.08
	if hit_timer>0.0: lean -= sin(hit_timer/0.18*PI)*0.22
	if dodge_timer>0.0:
		lean += sin(dodge_timer/0.24*PI)*0.60
		roll += sin(dodge_timer/0.24*PI)*0.15
	rotation.x = lerpf(rotation.x,lean,1.0-exp(-28.0*delta))
	rotation.z = lerpf(rotation.z,roll,1.0-exp(-28.0*delta))
	rotation.y = lerp_angle(rotation.y,PI+twist,1.0-exp(-28.0*delta))
	# Sample the strike at its gameplay contact, not just total clip duration.
	if attack_timer>0.0 and active_attack_clip!=&"" and (delta>0.0 or committed_elapsed>=0.0):
		sync_melee_phase(attack_phase(),contact_time,attack_duration)
	var hand = Vector3(-0.48,0.85,0.28)
	if skeleton!=null and hand_index>=0:
		var candidate = to_local(skeleton.to_global(skeleton.get_bone_global_pose(hand_index).origin))
		if candidate.is_finite() and candidate.length()<3.0: hand = candidate
	if bat!=null:
		bat.position = hand+Vector3(0,0.06*absf(swing),0.04)
		bat.rotation = Vector3(0.8+swing*0.75,0,swing*1.2*alternate)
	if weapon_prop!=null:
		weapon_prop.position = hand
		if weapon_kind==1:
			weapon_prop.rotation = Vector3(0.55+swing*1.65,0,swing*0.28)
		else:
			weapon_prop.rotation = Vector3(-0.12-swing*0.30,0,PI*0.5)
			if reload_fraction>=0.0:
				weapon_prop.rotation.x += sin(reload_fraction*PI)*0.75
				weapon_prop.position.y -= sin(reload_fraction*PI)*0.14

	if is_instance_valid(imported_weapon):
		imported_weapon.position = hand
		imported_weapon.rotation = Vector3(0.8+swing*0.75,0,swing*1.2*alternate)
		if weapon_kind==1: imported_weapon.rotation = Vector3(0.55+swing*1.65,0,swing*0.28)
		_update_native_weapon_grip()

## Follow the final skeleton pose, including animation LOD/manual sampling.
## Keep the prop scale independent from the character normalization.
func _update_native_weapon_grip() -> void:
	if (not native_rig and not realistic_human) or zombie or not is_instance_valid(skeleton) or hand_index<0 or not is_instance_valid(imported_weapon): return
	# Skeleton updates can fire while a pooled actor is detached or being initialized.
	if not is_inside_tree() or not skeleton.is_inside_tree() or not imported_weapon.is_inside_tree(): return
	if hand_index>=skeleton.get_bone_count(): return
	var grip: Transform3D = global_transform.affine_inverse()*skeleton.global_transform*skeleton.get_bone_global_pose(hand_index)
	if realistic_human:
		if skeleton.get_bone_name(hand_index)!=&"WeaponR": return
		# Ara socket +Y follows the grip; imported bat/axe/spear shaft is +Z.
		imported_weapon.transform = Transform3D(grip.basis.orthonormalized()*Basis(Vector3.RIGHT,-PI*0.5),grip.origin)
		return
	if skeleton.get_bone_name(hand_index)!=&"Middle1.L": return
	var pose_basis: Basis = grip.basis.orthonormalized()*Basis(NATIVE_GRIP_ROTATION.normalized())
	imported_weapon.transform = Transform3D(pose_basis,grip*NATIVE_GRIP_OFFSET)

func strike(style: int = 0,windup: float = 0.10,recovery: float = 0.22) -> void:
	attack_style = style
	attack_alternate = not attack_alternate
	contact_time = maxf(0.0,windup)
	attack_duration = maxf(0.1,windup+recovery)
	attack_timer = attack_duration
	active_attack_clip = attack_clip
	if not zombie and style>=0 and style<weapon_clips.size() and weapon_clips[style]!=&"": active_attack_clip = weapon_clips[style]
	if not zombie and style==3 and animator!=null:
		var stab = find_clip(["stab","thrust"])
		if stab!=&"": active_attack_clip = stab
	if animator!=null and active_attack_clip!=&"":
		animator.stop()
		animator.speed_scale = 1.0
		animator.play(active_attack_clip,0.04,1.0)
		animator.speed_scale = animator.get_animation(active_attack_clip).length/attack_duration

func cancel_strike() -> void:
	attack_timer = 0.0
	active_attack_clip = &""

func begin_death() -> bool:
	cancel_strike()
	frozen = false
	if animator!=null and death_clip!=&"":
		animator.play(death_clip,0.08)
		animator.speed_scale = 1.0
		return true
	set_frozen(true)
	return false

func set_frozen(value: bool) -> void:
	frozen = value
	if animator!=null: animator.speed_scale = 0.0 if value else 1.0

func prop_box(parent: Node3D, size: Vector3, pos: Vector3, color: Color) -> MeshInstance3D:
	var node = MeshInstance3D.new()
	var shape = BoxMesh.new()
	shape.size = size
	node.mesh = shape
	var material = StandardMaterial3D.new()
	material.albedo_color = color
	node.material_override = material
	parent.add_child(node)
	node.position = pos
	return node

func set_weapon(kind: int) -> void:
	if is_instance_valid(imported_weapon):
		imported_weapon.hide()
		imported_weapon.queue_free()
		imported_weapon = null
	weapon_kind = kind
	cancel_strike()
	if bat==null:
		return
	bat.visible = kind==0
	if is_instance_valid(weapon_prop):
		weapon_prop.hide()
		weapon_prop.queue_free()
		weapon_prop = null
	if kind in [0,1,3]:
		var path = "res://assets/models/apocalypse/"+({0:"bat",1:"axe",3:"spear"}[kind])+".gltf"
		if ResourceLoader.exists(path):
			var resource = load(path) as PackedScene
			if resource!=null:
				imported_weapon = Node3D.new()
				add_child(imported_weapon)
				var prop = resource.instantiate() as Node3D
				imported_weapon.add_child(prop)
				var bounds = AABB()
				var found = false
				for item in prop.find_children("*","MeshInstance3D",true,false):
					var b = prop.global_transform.affine_inverse()*item.global_transform*item.get_aabb()
					bounds = bounds.merge(b) if found else b
					found = true
				if found:
					var extent = maxf(bounds.size.x,maxf(bounds.size.y,bounds.size.z))
					if extent>0.001:
						prop.scale *= (1.75 if kind==3 else 0.82)/extent
						# Do not recenter authored grip-origin assets on the native rig.
						if not realistic_human and (not native_rig or skeleton==null or hand_index<0 or skeleton.get_bone_name(hand_index)!=&"Middle1.L"):
							prop.position = -bounds.get_center()*prop.scale+Vector3(0,0.25,0)
				imported_weapon.position = Vector3(-0.48,0.85,0.28)
				_update_native_weapon_grip()
				if illustrated_player: style_held_prop(imported_weapon,true)
				bat.hide()
	if kind==0 or (kind==3 and is_instance_valid(imported_weapon)):
		return
	weapon_prop = Node3D.new()
	add_child(weapon_prop)
	weapon_prop.position = Vector3(-0.47,0.85,0.28)
	if kind==1:
		prop_box(weapon_prop,Vector3(0.09,0.82,0.09),Vector3(0,0,0),Color("#795837"))
		prop_box(weapon_prop,Vector3(0.32,0.25,0.11),Vector3(0.08,0.34,0),Color("#929b9d"))
		weapon_prop.rotation.x = 0.55
		if is_instance_valid(imported_weapon): weapon_prop.hide()
	elif kind==3:
		prop_box(weapon_prop,Vector3(0.055,1.55,0.055),Vector3(0,0.5,0),Color("#795837"))
		prop_box(weapon_prop,Vector3(0.11,0.22,0.07),Vector3(0,1.30,0),Color("#929b9d"))
	else:
		prop_box(weapon_prop,Vector3(0.13,0.13,0.70),Vector3(0,0,0.1),Color("#76543a"))
		prop_box(weapon_prop,Vector3(0.78,0.07,0.10),Vector3(0,0,0.33),Color("#737d81"))
		prop_box(weapon_prop,Vector3(0.44,0.025,0.025),Vector3(0,0,-0.02),Color("#d0c5a3"))

## Called only by open-world NPC adapters; combat and close models stay full-rate.
func apply_animation_lod(distance_sq: float,delta: float,combat: bool = false) -> void:
	if animator==null: return
	var reduced: bool = distance_sq>225.0 and not combat and attack_timer<=0.0
	if reduced:
		animator.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		animation_debt += delta
		if animation_debt>=0.10:
			animator.advance(animation_debt)
			animation_debt = 0.0
	else:
		if animator.callback_mode_process==AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL:
			animator.advance(animation_debt)
			animation_debt = 0.0
			animator.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE

## Reset transient visual state when a pooled model acquires a new identity.
func reset_actor_pose() -> void:
	cancel_strike()
	hit_timer = 0.0
	dodge_timer = 0.0
	reload_fraction = -1.0
	blend = 0.0
	cycle = 0.0
	gait_speed = 0.0
	gait_running = false
	rotation = Vector3(0,PI,0)
	reset_animation_lod()
	set_frozen(false)
	if animator!=null and idle_clip!=&"":
		animator.stop()
		animator.play(idle_clip)
		animator.advance(0.0)
	_update_native_weapon_grip()

func reset_animation_lod() -> void:
	animation_debt = 0.0
	if animator!=null:
		animator.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE

## Explicit sampling for the open-world player. Preserve original animation
## lengths, but map the authored strike midpoint onto the gameplay contact.
## The midpoint is a provisional art tuning value; verify with visual capture.
func sync_melee_phase(elapsed: float,windup: float,duration: float) -> void:
	if animator==null or active_attack_clip==&"": return
	var clip: Animation = animator.get_animation(active_attack_clip)
	if clip==null: return
	var contact_fraction: float = 0.45
	var phase: float = lerpf(0.0,contact_fraction,clampf(elapsed/maxf(0.001,windup),0.0,1.0)) if elapsed<windup else lerpf(contact_fraction,1.0,clampf((elapsed-windup)/maxf(0.001,duration-windup),0.0,1.0))
	if animator.current_animation!=active_attack_clip: animator.play(active_attack_clip,0.0)
	animator.speed_scale = 0.0
	animator.seek(phase*clip.length,true)
