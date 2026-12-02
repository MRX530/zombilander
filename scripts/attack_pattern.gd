extends RefCounted
const Geometry = preload("res://scripts/combat_geometry.gd")
const Rules = preload("res://scripts/rules.gd")
const NONE = 0
const CLAW = 1
const LUNGE = 2
const HEAVY = 3
const SWEEP = 4
const SLAM = 5

static func select(kind: int,sequence: int) -> int:
	if kind==3: return SLAM if sequence%2==0 else SWEEP
	if kind==1: return LUNGE
	if kind==2: return HEAVY
	return CLAW

static func reach(pattern: int) -> float:
	return [1.5,1.55,2.1,1.85,2.75,2.55][clampi(pattern,0,5)]

static func half_angle(pattern: int) -> float:
	return deg_to_rad([180.0,55.0,28.0,60.0,100.0,180.0][clampi(pattern,0,5)])

static func windup(kind: int,pattern: int,enraged: bool) -> float:
	if pattern==SLAM: return 0.9 if enraged else 1.20
	if pattern==SWEEP: return 0.65 if enraged else 0.90
	if pattern==LUNGE: return 0.36
	return maxf(0.35,Rules.enemy_windup(kind))

static func recovery(kind: int,pattern: int,enraged: bool) -> float:
	if pattern==SLAM: return 1.15 if enraged else 1.65
	if pattern==SWEEP: return 0.90 if enraged else 1.25
	return Rules.enemy_attack_interval(kind)

static func multiplier(pattern: int) -> float:
	return 1.30 if pattern==SLAM else (1.12 if pattern==HEAVY else 1.0)

static func name_for(pattern: int) -> String:
	return ["","ZARPA","EMBESTIDA","GOLPE PESADO","BARRIDO","IMPACTO"][clampi(pattern,0,5)]

static func contains(origin: Vector3,facing: Vector3,target: Vector3,pattern: int) -> bool:
	var diff = Geometry.flat(target-origin)
	var distance = diff.length()
	if distance>reach(pattern): return false
	if distance<0.01 or pattern==SLAM or pattern==NONE: return true
	return Geometry.flat(facing).normalized().dot(diff/distance)>=cos(half_angle(pattern))-0.0001

static func make_warning(parent: Node3D) -> MeshInstance3D:
	var warning = MeshInstance3D.new()
	warning.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material = StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.albedo_color = Color(0.95,0.44,0.14,0.28)
	warning.material_override = material
	parent.add_child(warning)
	warning.hide()
	return warning

static func show_warning(warning: MeshInstance3D,pattern: int,enraged: bool) -> void:
	var mesh = ImmediateMesh.new()
	var angle = half_angle(pattern)
	var radius = reach(pattern)
	var segments = 24 if pattern==SLAM else 16
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(segments):
		var a = -angle+2.0*angle*float(i)/segments
		var b = -angle+2.0*angle*float(i+1)/segments
		var edge_a = Vector3(sin(a)*radius,0,-cos(a)*radius)
		var edge_b = Vector3(sin(b)*radius,0,-cos(b)*radius)
		for q in [Vector3.ZERO,edge_a,edge_b]: mesh.surface_add_vertex(q)
	mesh.surface_end()
	warning.mesh = mesh
	warning.position = Vector3(0,0.045,0)
	warning.material_override.albedo_color = Color(0.95,0.20,0.12,0.34) if enraged else Color(0.95,0.48,0.15,0.28)
	warning.show()
