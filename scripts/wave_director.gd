extends RefCounted
const Rules = preload("res://scripts/rules.gd")
const TITLES = ["Primer contacto","Los corredores","Marea veloz","Asedio","El Coloso","El grito","Contagio","Asedio doble","La última marea","Última resistencia"]
const EVENTS = ["normal","normal","rush","siege","boss","mixed","mixed","siege","rush","boss"]
# Enemy mix per level: standard, runner, brute, screamer, toxic.
const MIX = [
	[1.0,0.0,0.0,0.0,0.0],
	[0.7,0.3,0.0,0.0,0.0],
	[0.35,0.65,0.0,0.0,0.0],
	[0.55,0.18,0.27,0.0,0.0],
	[0.60,0.25,0.15,0.0,0.0],
	[0.45,0.25,0.20,0.10,0.0],
	[0.40,0.25,0.15,0.10,0.10],
	[0.30,0.20,0.30,0.10,0.10],
	[0.25,0.45,0.10,0.10,0.10],
	[0.30,0.25,0.25,0.10,0.10]
]
const KINDS = [0,1,2,5,6]

static func make_plan(wave: int,difficulty: int,seed_value: int,hostility: int = 0,hostile_groups: Array = [],pressure: float = 1.0) -> Dictionary:
	var rng = RandomNumberGenerator.new()
	rng.seed = seed_value
	var level = clampi(wave,1,10)
	var factor = clampf(pressure,0.85,1.25) if wave>2 else 1.0
	var raid_count = clampi(hostility*2,0,6)
	var count = clampi(roundi(Rules.wave_count(wave,difficulty)*factor)+raid_count,4,100)
	var event: String = EVENTS[level-1]
	var title: String = TITLES[level-1]
	if wave>10:
		event = "boss" if wave%5==0 else ("rush" if wave%3==0 else ("siege" if wave%4==0 else "mixed"))
		title = "El Coloso" if event=="boss" else ("Marea veloz" if event=="rush" else ("Asedio" if event=="siege" else "Horda veterana"))
	var boss_count = 1 if event=="boss" else 0
	raid_count = mini(raid_count,maxi(0,count-boss_count-3))
	var ordinary_count = count-raid_count-boss_count
	var mix: Array = MIX[level-1]
	var pool: Array[int] = []
	var fractions: Array[float] = []
	for i in range(KINDS.size()):
		var exact = ordinary_count*float(mix[i])
		var amount = floori(exact)
		if mix[i]>0 and i>=3: amount = maxi(1,amount)
		fractions.append(exact-amount)
		for j in range(amount): pool.append(KINDS[i])
	while pool.size()<ordinary_count:
		var best = 0
		for i in range(1,fractions.size()):
			if fractions[i]>fractions[best]: best = i
		pool.append(KINDS[best])
		fractions[best] -= 1.0
	while pool.size()>ordinary_count:
		var common = pool.find(0)
		pool.remove_at(common if common>=0 else 0)
	# Seeded Fisher-Yates: no global random state and no random loss of specialists.
	for i in range(pool.size()-1,0,-1):
		var j = rng.randi_range(0,i)
		var swap = pool[i]
		pool[i] = pool[j]
		pool[j] = swap
	var group_count = 1 if wave==1 else (2 if wave<=4 else (3 if wave<=10 else 4))
	var kinds: Array[int] = []
	var sides: Array[int] = []
	var raiders: Array[int] = []
	var ends: Array[int] = []
	var intervals: Array[float] = []
	var focus_side = rng.randi_range(0,3)
	var cursor = 0
	for group in range(group_count):
		var target_end = roundi(float(ordinary_count)*float(group+1)/group_count)
		while cursor<target_end:
			kinds.append(pool[cursor])
			var side = rng.randi_range(0,3)
			if event=="siege" and rng.randf()<0.75: side = (focus_side+group)%4
			sides.append(side)
			raiders.append(-1)
			cursor += 1
		if group==group_count-1:
			if boss_count>0:
				kinds.append(3)
				sides.append((focus_side+2)%4)
				raiders.append(-1)
			for j in range(raid_count):
				var faction = int(hostile_groups[mini(j/2,hostile_groups.size()-1)]) if not hostile_groups.is_empty() else -1
				kinds.append(4)
				sides.append([0,1,3][clampi(faction,0,2)])
				raiders.append(faction)
		ends.append(kinds.size())
		var modifier = 0.84 if event=="rush" else (1.12 if event=="boss" else 1.0)
		intervals.append(maxf(0.35,Rules.spawn_interval(wave)*modifier*(1.0-0.09*group)/sqrt(factor)))
	if raid_count>0: title += " + incursión"
	return {"event":event,"title":title,"kinds":kinds,"sides":sides,"raiders":raiders,"interval":intervals[0],"group_ends":ends,"group_intervals":intervals,"breather":3.0 if wave<=4 else 4.0,"wood":3+level+(3 if boss_count>0 else 0),"metal":1+floori(level/2.0)+(3 if boss_count>0 else 0)}

static func group_index(plan: Dictionary,slot: int) -> int:
	var ends: Array = plan.get("group_ends",[])
	for i in range(ends.size()):
		if slot<ends[i]: return i
	return maxi(0,ends.size()-1)

static func group_count(plan: Dictionary) -> int:
	return maxi(1,plan.get("group_ends",[]).size())

static func starts_group(plan: Dictionary,slot: int) -> bool:
	return slot>0 and slot<plan.get("kinds",[]).size() and slot in plan.get("group_ends",[])

static func interval_after(plan: Dictionary,slot: int) -> float:
	var intervals: Array = plan.get("group_intervals",[])
	if starts_group(plan,slot): return float(plan.get("breather",3.0))
	return float(intervals[group_index(plan,slot)]) if not intervals.is_empty() else float(plan.get("interval",1.0))

static func composition(plan: Dictionary) -> String:
	var parts: Array[String] = []
	for kind in [0,1,2,5,6,3,4]:
		var amount: int = plan.get("kinds",[]).count(kind)
		if amount>0: parts.append("%d %s" % [amount,Rules.kind_name(kind).to_lower()])
	return " · ".join(parts)
