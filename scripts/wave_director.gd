extends RefCounted
const Rules = preload("res://scripts/rules.gd")
static func make_plan(wave: int, difficulty: int, seed_value: int, hostility: int = 0) -> Dictionary:
	var rng = RandomNumberGenerator.new()
	rng.seed = seed_value
	var count = mini(100,Rules.wave_count(wave,difficulty)+hostility*2)
	var title = "Horda errante"
	var event = "normal"
	var interval_factor = 1.0
	var reward_wood = 2
	var reward_metal = 1
	if wave % 5 == 0:
		event = "boss"
		title = "El Coloso"
		interval_factor = 1.12
		reward_wood = 5
		reward_metal = 4
	elif wave >= 3 and wave % 3 == 0:
		event = "rush"
		title = "Marea veloz"
		interval_factor = 0.72
		reward_wood = 3
		reward_metal = 2
	elif wave >= 4 and wave % 4 == 0:
		event = "siege"
		title = "Asedio"
		interval_factor = 1.08
		reward_wood = 4
		reward_metal = 2
	var kinds: Array[int] = []
	var sides: Array[int] = []
	var focus_side = rng.randi_range(0,3)
	for i in range(count):
		var kind = Rules.enemy_kind(wave,rng.randf())
		var side = rng.randi_range(0,3)
		if event == "boss" and i == mini(2,count-1):
			kind = 3
		elif event == "rush" and i%3 != 0:
			kind = 1
		elif event == "siege":
			if i%3 == 0:
				kind = 2
			if i%4 != 3:
				side = focus_side
		kinds.append(kind)
		sides.append(side)
	return {"event":event,"title":title,"kinds":kinds,"sides":sides,
		"interval":maxf(0.35,Rules.spawn_interval(wave)*interval_factor),
		"wood":reward_wood,"metal":reward_metal}
