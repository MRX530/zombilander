extends RefCounted
const ITEMS = ["food","water","cloth","medicine","fuel"]
const NAMES = ["Comida","Agua","Tela","Medicina","Combustible"]
const CAPACITY = 24
const JOBS = ["Auto","Recolectar","Reparar","Vigilar","Descansar"]
const SKILLS = ["combat","craft","gather"]
var pack: Dictionary = {"food":3,"water":3,"cloth":1,"medicine":1,"fuel":0}
var stock: Dictionary = {"food":0,"water":0,"cloth":0,"medicine":0,"fuel":0}
var hunger: float = 100.0
var thirst: float = 100.0
var fatigue: float = 0.0
var infection: float = 0.0
var wound: float = 0.0
var armor: float = 0.0
var xp: Dictionary = {"combat":0,"craft":0,"gather":0}
var jobs: Array[int] = [0,0,0,0]
var auto_supply: bool = true
var supply_clock: float = 0.0

func carried() -> int:
	var total = 0
	for key in ITEMS:
		total += int(pack[key])
	return total

func add(key: String,amount: int,to_stock: bool = false) -> bool:
	if not key in ITEMS or amount<=0:
		return false
	var target = stock if to_stock else pack
	if int(target[key])+amount>999 or (not to_stock and carried()+amount>CAPACITY):
		return false
	target[key] += amount
	return true

func transfer(deposit: bool) -> int:
	var count = 0
	for key in ITEMS:
		var source = pack if deposit else stock
		var dest = stock if deposit else pack
		var amount = mini(int(source[key]),999-int(dest[key]) if deposit else CAPACITY-carried())
		if amount<=0:
			continue
		source[key] -= amount
		dest[key] += amount
		count += amount
	return count

func level(key: String) -> int:
	return mini(10,floori(float(xp.get(key,0))/20.0))

func gain(key: String,amount: int) -> void:
	if key in SKILLS and amount>0:
		xp[key] = mini(200,int(xp[key])+amount)

func use(game,key: String) -> bool:
	if not key in ITEMS or int(pack[key])<=0:
		return false
	match key:
		"food":
			if hunger>=99.0: return false
			hunger = minf(100.0,hunger+38.0)
		"water":
			if thirst>=99.0: return false
			thirst = minf(100.0,thirst+45.0)
		"medicine":
			if game.player_hp>=100 and infection<=0 and wound<=0: return false
			game.player_hp = minf(100.0,game.player_hp+28.0)
			infection = maxf(0.0,infection-35.0)
			wound = maxf(0.0,wound-50.0)
		"cloth":
			if wound<=0: return false
			wound = maxf(0.0,wound-25.0)
		"fuel":
			if fatigue<10.0: return false
			if game.phase!=1 or not game.near_bench(): return false
			fatigue = maxf(0.0,fatigue-30.0)
	pack[key] -= 1
	return true

func craft(game,key: String) -> bool:
	if game.phase!=1 or not game.near_bench():
		game.notify("Acércate a la mesa durante el día.")
		return false
	match key:
		"medicine":
			if game.metal<1 or pack.cloth<2 or carried()-2>=CAPACITY: return false
			game.metal -= 1
			pack.cloth -= 2
			pack.medicine += 1
		"armor":
			if game.metal<3 or pack.cloth<2 or armor>=95.0: return false
			game.metal -= 3
			pack.cloth -= 2
			armor = 100.0
		"water":
			if game.wood<1 or pack.fuel<1 or carried()>=CAPACITY: return false
			game.wood -= 1
			pack.fuel -= 1
			pack.water += 2
		_: return false
	gain("craft",4)
	return true

func hurt(amount: float,zombie: bool) -> float:
	var absorbed = amount*0.32 if armor>0.0 else 0.0
	armor = maxf(0.0,armor-amount*1.8)
	var actual = amount-absorbed
	wound = minf(100.0,wound+actual*0.6)
	if zombie:
		infection = minf(100.0,infection+actual*0.20)
	return actual

func step(game,delta: float) -> void:
	var survival_factor = [0.75,1.0,1.15][clampi(game.difficulty,0,2)]
	hunger = maxf(0.0,hunger-delta*0.065*survival_factor)
	thirst = maxf(0.0,thirst-delta*(0.12 if game.sprinting else 0.085)*survival_factor)
	fatigue = clampf(fatigue+delta*(0.16 if game.sprinting else (0.035 if game.phase==2 else -0.055)),0.0,100.0)
	if infection>0.0:
		infection = minf(100.0,infection+delta*0.025)
	var damage = (0.30 if hunger<=0 else 0.0)+(0.45 if thirst<=0 else 0.0)+(0.25 if infection>=80 else 0.0)+(0.12 if wound>=70 else 0.0)
	game.player_hp = maxf(0.0,game.player_hp-damage*delta)
	if fatigue>65.0:
		game.stamina = minf(game.stamina,100.0-(fatigue-65.0)*0.7)
	supply_clock -= delta
	if auto_supply and supply_clock<=0.0:
		supply_clock = 2.0
		if hunger<=35.0: use(game,"food")
		if thirst<=35.0: use(game,"water")
		if game.player_hp<45 or infection>=40.0: use(game,"medicine")

func snapshot() -> Dictionary:
	return {"pack":pack.duplicate(),"stock":stock.duplicate(),"hunger":hunger,"thirst":thirst,"fatigue":fatigue,"infection":infection,"wound":wound,"armor":armor,"xp":xp.duplicate(),"jobs":jobs.duplicate(),"auto_supply":auto_supply}

static func valid_snapshot(data) -> bool:
	if not data is Dictionary: return false
	for name in ["pack","stock"]:
		var items = data.get(name)
		if not items is Dictionary: return false
		var total = 0
		for key in ITEMS:
			if not items.get(key) is int or items[key]<0 or items[key]>999: return false
			total += int(items[key])
		if name=="pack" and total>CAPACITY: return false
	for key in ["hunger","thirst","fatigue","infection","wound","armor"]:
		var value = data.get(key)
		if not (value is int or value is float) or not is_finite(float(value)) or value<0 or value>100: return false
	if not data.get("xp") is Dictionary: return false
	for key in SKILLS:
		if not data.xp.get(key) is int or data.xp[key]<0 or data.xp[key]>200: return false
	if not data.get("jobs") is Array or data.jobs.size()!=4: return false
	for job in data.jobs:
		if not job is int or job<0 or job>=JOBS.size(): return false
	return data.get("auto_supply") is bool

func restore(data: Dictionary) -> bool:
	if not valid_snapshot(data): return false
	pack = data.pack.duplicate()
	stock = data.stock.duplicate()
	xp = data.xp.duplicate()
	jobs.assign(data.jobs)
	hunger = data.hunger
	thirst = data.thirst
	fatigue = data.fatigue
	infection = data.infection
	wound = data.wound
	armor = data.armor
	auto_supply = data.auto_supply
	return true
