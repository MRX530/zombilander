extends RefCounted
const Rules = preload("res://scripts/rules.gd")
static func make_plan(wave: int, difficulty: int, seed_value: int, hostility: int = 0, hostile_groups: Array = [], pressure: float = 1.0) -> Dictionary:
	var rng = RandomNumberGenerator.new()
	rng.seed = seed_value
	var factor = clampf(pressure,0.85,1.25) if wave>2 else 1.0
	var count = clampi(roundi(Rules.wave_count(wave,difficulty)*factor)+hostility*2,4,100)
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
	var raiders: Array[int] = []
	var raid_count = mini(hostility*2,maxi(0,count-3))
	if raid_count>0:
		title += " + incursión"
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
		if wave>=6 and i==mini(1,count-1) and event!="boss": kind = 5
		if wave>=7 and i==mini(3,count-1): kind = 6
		var raider_faction = -1
		if i>=count-raid_count:
			kind = 4
			if not hostile_groups.is_empty():
				raider_faction = int(hostile_groups[mini((i-(count-raid_count))/2,hostile_groups.size()-1)])
				side = [0,1,3][clampi(raider_faction,0,2)]
		kinds.append(kind)
		sides.append(side)
		raiders.append(raider_faction)
	return {"event":event,"title":title,"kinds":kinds,"sides":sides,"raiders":raiders,
		"interval":maxf(0.35,Rules.spawn_interval(wave)*interval_factor/sqrt(factor)),
		"wood":reward_wood,"metal":reward_metal}
