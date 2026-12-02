extends Node3D
const LIMIT = 32
var enabled: bool = true
var effects: Array[Dictionary] = []
var corpses: Array[Dictionary] = []
var rng = RandomNumberGenerator.new()
var shared: Dictionary = {}

func burst(pos: Vector3,tint: Color,count: int = 8) -> void:
	if not enabled or effects.size()>=LIMIT: return
	var node = CPUParticles3D.new()
	node.amount = mini(count,5) if OS.has_feature("mobile") else count
	node.one_shot = true
	node.lifetime = 0.36
	node.explosiveness = 1.0
	node.direction = Vector3.UP
	node.spread = 65.0
	node.gravity = Vector3(0,-7,0)
	node.initial_velocity_min = 1.2
	node.initial_velocity_max = 3.0
	node.scale_amount_min = 0.4
	node.scale_amount_max = 1.0
	var key = tint.to_html()
	if not shared.has(key):
		var shape = BoxMesh.new()
		shape.size = Vector3(0.075,0.075,0.075)
		var mat = StandardMaterial3D.new()
		mat.albedo_color = tint
		mat.roughness = 0.95
		shape.material = mat
		shared[key] = shape
	node.mesh = shared[key]
	add_child(node)
	node.position = pos
	node.emitting = true
	effects.append({"node":node,"life":0.65})

func fallen(body: Node3D,visual) -> void:
	if not is_instance_valid(body): return
	if not enabled:
		body.queue_free()
		return
	for label in body.find_children("*","Label3D",true,false):
		label.hide()
	var animated = visual.begin_death()
	if corpses.size()>= (5 if OS.has_feature("mobile") else 12):
		corpses[0].node.queue_free()
		corpses.pop_front()
	corpses.append({"node":body,"age":0.0,"start":body.position,"animated":animated})

func step(delta: float) -> void:
	for i in range(effects.size()-1,-1,-1):
		effects[i].life -= delta
		if effects[i].life<=0:
			effects[i].node.queue_free()
			effects.remove_at(i)
	for i in range(corpses.size()-1,-1,-1):
		var corpse = corpses[i]
		corpse.age += delta
		var body = corpse.node
		if not corpse.animated:
			body.rotation.x = lerpf(body.rotation.x,-PI*0.47,1.0-exp(-9.0*delta))
		if corpse.age>3.0:
			body.position.y = corpse.start.y-minf(1.2,(corpse.age-3.0)*0.7)
		if corpse.age>5.0:
			body.queue_free()
			corpses.remove_at(i)

func clear_corpses() -> void:
	for corpse in corpses:
		corpse.node.queue_free()
	corpses.clear()
