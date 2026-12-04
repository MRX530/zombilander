extends RefCounted
const ROLES: Array[String] = ["scavenger","guard","medic","worker"]
static func role_for(seed_value: int,id: String) -> String:
	var rng = RandomNumberGenerator.new()
	rng.seed = hash([seed_value,id,0x41ab])
	return ROLES[rng.randi_range(0,3)]

static func create(seed_value: int,id: String,position: Vector2,home: Vector2,group: String) -> Dictionary:
	var rng = RandomNumberGenerator.new()
	rng.seed = hash([seed_value,id,0x41ab])
	var role: String = ROLES[rng.randi_range(0,3)]
	var courage: float = rng.randf_range(0.15,0.85)
	return {"id":id,"position":position,"home":home,"group":group,"role":role,
		"courage":courage,"generosity":rng.randf_range(0.15,0.95),"skill":rng.randf_range(0.3,0.9),
		"hp":100.0,"hunger":rng.randf_range(20.0,60.0),"thirst":rng.randf_range(20.0,60.0),
		"fatigue":rng.randf_range(15.0,60.0),"food":1,"water":1,
		"task":"patrol","goal":home,"facing":Vector2.DOWN,"cooldown":0.0,"clock":0.0}
