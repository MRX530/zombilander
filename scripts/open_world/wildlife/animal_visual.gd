extends Node3D
const MODELS = {"dog":preload("res://assets/models/wildlife/shepherd.gltf"),"chicken":preload("res://assets/models/wildlife/chicken.gltf"),"pig":preload("res://assets/models/wildlife/pig.gltf")}
var animator: AnimationPlayer
var model: Node3D
var kind: String

func setup(species: String) -> void:
	kind = species
	model = MODELS[kind].instantiate() as Node3D
	add_child(model)
	var bounds = AABB()
	var found: bool = false
	for item in model.find_children("*","MeshInstance3D",true,false):
		var mesh = item as MeshInstance3D
		var box: AABB = model.global_transform.affine_inverse()*mesh.global_transform*mesh.get_aabb()
		bounds = bounds.merge(box) if found else box
		found = true
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if found and bounds.size.y>0.001:
		var height: float = {"dog":0.65,"chicken":0.34,"pig":0.75}[kind]
		var factor: float = height/bounds.size.y
		model.scale *= factor
		model.position = -Vector3(bounds.get_center().x,bounds.position.y,bounds.get_center().z)*factor
	var players = model.find_children("*","AnimationPlayer",true,false)
	if not players.is_empty(): animator = players[0] as AnimationPlayer
	pose("idle")

func pose(state: String) -> void:
	if animator==null: return
	var desired: String = "Idle"
	if state=="flee": desired = "Run"
	elif state=="walk": desired = "Run" if kind=="chicken" else "Walk"
	elif state=="feed": desired = {"dog":"Eating","chicken":"Idle_Peck","pig":"Idle_Eating"}[kind]
	for key in animator.get_animation_list():
		if String(key).get_slice("/",String(key).get_slice_count("/")-1)!=desired: continue
		if animator.current_animation!=key:
			animator.get_animation(key).loop_mode = Animation.LOOP_LINEAR
			animator.play(key,0.15)
		return
