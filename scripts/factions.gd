extends RefCounted
const NAMES = ["Colonos", "Chatarreros", "Errantes"]
const ACTIONS = ["Explorar","Recolectar","Construir","Protegerse","Apoyar","Incursión","Comerciar"]
var reputation: Array[int] = [0,0,0]
var traded_wave: int = 0
var simulated_day: int = 0
# Three bilateral relationships: 0/1, 0/2, 1/2.
var relations: Array[int] = [-20,10,5]
var last_event: String = ""
var groups: Array[Dictionary] = [
	{"wood":24,"metal":10,"food":16,"population":8,"influence":12,"action":"Explorar"},
	{"wood":12,"metal":24,"food":14,"population":7,"influence":12,"action":"Explorar"},
	{"wood":14,"metal":12,"food":24,"population":6,"influence":10,"action":"Explorar"}
]

func pair_index(a: int,b: int) -> int:
	return a+b-1

func bilateral(a: int,b: int) -> int:
	return 100 if a==b else relations[pair_index(a,b)]

func relation(index: int) -> String:
	var score = reputation[index]
	if score >= 30:
		return "aliados"
	if score <= -25:
		return "hostiles"
	return "neutrales"

func choose_action(index: int,day: int) -> String:
	var s = groups[index]
	if s.food<6: return "Recolectar"
	var threat = 0.0
	for other in range(3):
		if other!=index: threat += maxf(0.0,-float(bilateral(index,other))-20.0)*0.35
	var scores = {"Recolectar":maxf(0.0,18.0-s.food)*2.5+maxf(0.0,10.0-s.wood)+maxf(0.0,8.0-s.metal)+5.0,"Explorar":6.0,"Construir":-100.0,"Protegerse":threat+(20.0 if day%5==0 else 0.0),"Apoyar":-100.0,"Incursión":-100.0,"Comerciar":8.0}
	if s.wood>=4 and s.metal>=2 and s.influence<35: scores.Construir = 12.0+(35-s.influence)*0.55
	if reputation[index]>=30 and s.wood>=6 and s.metal>=3: scores.Apoyar = 24.0+float(reputation[index])*0.09
	if reputation[index]<=-25 and s.metal>=5 and s.food>=12 and s.population>=3: scores.Incursión = 18.0-float(reputation[index])*0.25
	if s.food<12: scores.Comerciar += 8.0
	var best = "Recolectar"
	for action in ACTIONS:
		if scores[action]>scores[best]: best = action
	return best

func advance_day(day: int, seed_value: int) -> void:
	if day<=simulated_day:
		return
	simulated_day = day
	var rng = RandomNumberGenerator.new()
	rng.seed = seed_value+day*7919
	for i in range(groups.size()):
		var s = groups[i]
		s.food = maxi(0,int(s.food)-maxi(1,ceili(float(s.population)/3.0)))
		s.action = choose_action(i,day)
		if s.action=="Recolectar" and s.food<6:
			s.food += 7+rng.randi_range(0,3)
		elif s.action=="Incursión":
			s.metal -= 2
		elif s.action in ["Protegerse","Apoyar"]:
			s.influence += 1
		elif s.action=="Construir":
			s.wood -= 4
			s.metal -= 2
			s.influence += 4
		if s.action=="Recolectar" or s.action=="Explorar":
			s.wood += 6 if i==0 else 2
			s.metal += 5 if i==1 else 2
			s.food += 5 if i==2 else 2
		elif s.action=="Comerciar":
			s.wood += 2
			s.metal += 2
			s.food += 3
		elif s.action=="Apoyar" and i==2:
			s.food += 2
		for key in ["wood","metal","food","influence"]:
			s[key] = clampi(s[key],0,120)
		if s.food>=25 and s.influence>=20 and day%4==0 and s.population<18:
			s.population += 1
			s.food -= 5
	resolve_diplomacy(day,rng)

func offer_text(index: int) -> String:
	if reputation[index]<=-25:
		return "Ofrenda de tregua: 4 madera + 2 metal"
	return ["2 metal → 6 madera","4 madera → 3 metal","2 madera + 1 metal → +35 vida"][index]

func trade(game, index: int) -> bool:
	if not game.FACTIONS_ENABLED or index < 0 or index >= NAMES.size() or game.phase != 1 or game.paused or not game.can_trade(index):
		return false
	if traded_wave == game.wave:
		game.notify("Ya negociaste con una facción hoy.")
		return false
	var s = groups[index]
	if reputation[index]<=-25:
		if game.wood<4 or game.metal<2:
			game.notify("Tregua: necesitas 4 madera y 2 metal.")
			return false
		game.wood -= 4
		game.metal -= 2
		s.wood = mini(120,s.wood+4)
		s.metal = mini(120,s.metal+2)
		reputation[index] = mini(100,reputation[index]+20)
		traded_wave = game.wave
		game.refresh_forecast()
		game.notify("Ofrenda aceptada. Reputación +20.")
		return true
	match index:
		0:
			if game.metal < 2 or s.wood<6:
				game.notify("Intercambio no disponible: faltan recursos.")
				return false
			game.metal -= 2
			game.wood += 6
			s.wood -= 6
			s.metal = mini(120,s.metal+2)
		1:
			if game.wood < 4 or s.metal<3:
				game.notify("Intercambio no disponible: faltan recursos.")
				return false
			game.wood -= 4
			game.metal += 3
			s.wood = mini(120,s.wood+4)
			s.metal -= 3
		2:
			if game.wood < 2 or game.metal < 1 or s.food<2:
				game.notify("Intercambio no disponible: faltan recursos.")
				return false
			game.wood -= 2
			game.metal -= 1
			s.wood = mini(120,s.wood+2)
			s.metal = mini(120,s.metal+1)
			s.food -= 2
			game.player_hp = minf(100.0,game.player_hp+35.0)
	reputation[index] = mini(100,reputation[index]+15)
	if index != 2:
		var rival = 1-index
		reputation[rival] = maxi(-100,reputation[rival]-10)
		if reputation[rival]<=-25:
			groups[rival].action = "Incursión"
	traded_wave = game.wave
	game.refresh_forecast()
	game.notify("Acuerdo con %s. Reputación +15." % NAMES[index])
	return true

func reward(game) -> void:
	if reputation[0]>=30 and groups[0].wood>=2:
		groups[0].wood -= 2
		game.wood += 2
	if reputation[1]>=30 and groups[1].metal>=1:
		groups[1].metal -= 1
		game.metal += 1
	if reputation[2]>=30 and groups[2].food>=1:
		groups[2].food -= 1
		game.player_hp = minf(100.0,game.player_hp+10)

func hostile_indices() -> Array[int]:
	var result: Array[int] = []
	for i in range(reputation.size()):
		if reputation[i]<=-25:
			result.append(i)
	return result

func hostile_count() -> int:
	return hostile_indices().size()

func snapshot() -> Dictionary:
	return {"day":simulated_day,"groups":groups.duplicate(true),"relations":relations.duplicate(),"last_event":last_event}

static func valid_snapshot(data) -> bool:
	if not data is Dictionary or not data.get("day") is int or data.day<0 or data.day>100000:
		return false
	if not data.get("groups") is Array or data.groups.size()!=3:
		return false
	for s in data.groups:
		if not s is Dictionary or not s.get("action") in ACTIONS:
			return false
		for key in ["wood","metal","food","population","influence"]:
			if not s.get(key) is int or s[key]<0 or s[key]>120:
				return false
	if data.has("relations"):
		if not data.relations is Array or data.relations.size()!=3:
			return false
		for score in data.relations:
			if not score is int or score< -100 or score>100:
				return false
	if data.has("last_event") and (not data.last_event is String or data.last_event.length()>256):
		return false
	return true

func restore(data: Dictionary) -> bool:
	if not valid_snapshot(data):
		return false
	simulated_day = data.day
	groups.assign(data.groups.duplicate(true))
	if data.has("relations"):
		relations.assign(data.relations)
	last_event = data.get("last_event","")
	return true

func resolve_diplomacy(day: int,rng: RandomNumberGenerator) -> void:
	last_event = ""
	var a = day%3
	var b = (a+1)%3
	# Choose the strongest available diplomatic opportunity, with the daily
	# rotation as deterministic tie-breaker.
	var best = -INF
	for offset in range(3):
		var candidate = (day+offset)%3
		var other = (candidate+1)%3
		var relation_score = bilateral(candidate,other)
		var l = groups[candidate]
		var rr = groups[other]
		var utility = 0.0
		if relation_score<=-35 and l.metal>=4 and rr.wood>=4: utility = 40.0-float(relation_score)*0.3
		elif relation_score>=-15 and l.wood>=7 and rr.metal>=7: utility = 10.0+float(relation_score)*0.15+maxf(0.0,15.0-l.metal)*0.4
		if utility>best:
			best = utility
			a = candidate
			b = other
	var left = groups[a]
	var right = groups[b]
	var index = pair_index(a,b)
	var score = relations[index]
	if score<=-35 and left.metal>=4 and right.wood>=4:
		left.metal -= 3
		right.wood -= 3
		left.wood = mini(120,left.wood+2)
		right.influence = maxi(0,right.influence-2)
		relations[index] = maxi(-100,score-4)
		last_event = "%s atacó los suministros de %s." % [NAMES[a],NAMES[b]]
	elif score>=-15 and left.wood>=7 and right.metal>=7:
		left.wood -= 3
		right.wood = mini(120,right.wood+3)
		right.metal -= 2
		left.metal = mini(120,left.metal+2)
		relations[index] = mini(100,score+5)
		last_event = "%s comerció con %s." % [NAMES[a],NAMES[b]]
	else:
		relations[index] = clampi(score+rng.randi_range(-5,5),-100,100)
		last_event = "%s y %s mantienen una relación %s." % [NAMES[a],NAMES[b],"tensa" if relations[index]<0 else "estable"]

func territory_radius(index: int) -> float:
	return clampf(3.0+float(groups[index].influence)*0.06,3.0,9.0)

func diplomacy_summary(index: int) -> String:
	var parts: Array[String] = []
	for other in range(3):
		if other!=index:
			parts.append("%s %d" % [NAMES[other],bilateral(index,other)])
	return " / ".join(parts)
