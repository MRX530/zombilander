extends RefCounted
const Inventory = preload("res://scripts/open_world/survival/inventory.gd")
const HUNGER_RATE: float = 0.045
const THIRST_RATE: float = 0.065
const SPRINT_THIRST_RATE: float = 0.12
const DEPRIVATION_DAMAGE: float = 0.25
var hunger: float = 15.0
var thirst: float = 15.0
var fatigue: float = 5.0
var hp: float = 100.0
var stamina: float = 100.0
var bleeding: float = 0.0
var infection: float = 0.0
var wetness: float = 0.0
var temperature: float = 36.8
var sickness: float = 0.0
var pain: float = 0.0
var trauma: float = 0.0

func step(delta: float,moving: bool,sprinting: bool,resting: bool,rest_bonus: float = 1.0,weather: int = 0,hour: float = 12.0,sheltered: bool = false) -> void:
	var dt: float = clampf(delta,0.0,0.25)
	if hp<=0.0: return
	hunger = minf(100.0,hunger+dt*HUNGER_RATE)
	thirst = minf(100.0,thirst+dt*(SPRINT_THIRST_RATE if sprinting and moving else THIRST_RATE))
	if resting:
		fatigue = maxf(0.0,fatigue-dt*3.5*rest_bonus)
	else:
		fatigue = minf(100.0,fatigue+dt*(0.16 if sprinting and moving else 0.045))
	if sprinting and moving:
		stamina = maxf(0.0,stamina-dt*18.0)
	else:
		stamina = minf(100.0,stamina+dt*(16.0 if resting else 9.0))
	# Weather and wounds evolve continuously, not once per rendered frame.
	var rain: bool = weather>=2 and not sheltered
	wetness = clampf(wetness+dt*(1.4 if rain else (-2.0 if sheltered else -0.35)),0.0,100.0)
	var daylight: float = clampf(sin((hour-6.0)*PI/12.0),0.0,1.0)
	var target_temperature: float = 36.6+daylight*0.5-wetness*0.026+(0.55 if moving and sprinting else 0.0)+(0.35 if sheltered else 0.0)
	temperature = move_toward(temperature,target_temperature,dt*0.025)
	if bleeding>0.0:
		hurt(dt*bleeding*0.009)
		bleeding = maxf(0.0,bleeding-dt*0.018)
	if infection>0.0:
		infection = minf(100.0,infection+dt*(0.09+wetness*0.0007))
		if infection>=60.0: hurt(dt*0.14)
	pain = maxf(0.0,pain-dt*(0.20 if resting else 0.045))
	trauma = maxf(0.0,trauma-dt*(0.10 if resting else 0.008))
	sickness = maxf(0.0,sickness-dt*(0.13 if resting else 0.04))
	thirst = minf(100.0,thirst+dt*(sickness*0.0012+maxf(0.0,temperature-37.5)*0.08))
	if temperature<35.0: fatigue = minf(100.0,fatigue+dt*0.14)
	if hunger>=100.0 or thirst>=100.0: hurt(dt*DEPRIVATION_DAMAGE)
	if temperature<34.0: hurt(dt*0.2)

func can_sprint() -> bool:
	return hp>0.0 and stamina>8.0 and fatigue<85.0 and thirst<95.0 and bleeding<70.0 and temperature>=34.5 and trauma<65.0

func hurt(amount: float) -> void:
	if is_finite(amount) and amount>0.0: hp = maxf(0.0,hp-amount)

func zombie_wound(amount: float) -> void:
	if hp<=0.0 or not is_finite(amount) or amount<=0.0: return
	hurt(amount)
	bleeding = minf(100.0,bleeding+amount*1.3)
	infection = minf(100.0,infection+amount*0.55)
	pain = minf(100.0,pain+amount*1.7)
	if amount>=18.0: trauma = minf(100.0,trauma+amount*0.8)

func movement_factor() -> float:
	var injury: float = 1.0-0.30*bleeding/100.0
	var illness: float = 1.0-0.18*maxf(sickness,infection)/100.0
	return clampf(injury*illness*(1.0-0.22*trauma/100.0)*(1.0-0.12*pain/100.0),0.40,1.0)

func use(inventory: Inventory,item: String) -> bool:
	if hp<=0.0: return false
	match item:
		"food":
			if hunger<5.0 or not inventory.remove(item): return false
			hunger = maxf(0.0,hunger-45.0)
		"water":
			if thirst<5.0 or not inventory.remove(item): return false
			thirst = maxf(0.0,thirst-50.0)
		"bandage":
			if (hp>=100.0 and bleeding<=0.0) or not inventory.remove(item): return false
			bleeding = maxf(0.0,bleeding-45.0)
			hp = minf(100.0,hp+25.0)
		"splint":
			if trauma<=0.0 or not inventory.remove(item): return false
			trauma = maxf(0.0,trauma-50.0)
			pain = maxf(0.0,pain-25.0)
		"antiseptic":
			if infection<=0.0 or not inventory.remove(item): return false
			infection = maxf(0.0,infection-45.0)
		"cooked_meat":
			if hunger<5.0 or not inventory.remove(item): return false
			hunger = maxf(0.0,hunger-55.0)
		"raw_meat":
			if hunger<5.0 or not inventory.remove(item): return false
			hunger = maxf(0.0,hunger-20.0)
			sickness = minf(100.0,sickness+35.0)
		"dirty_water":
			if thirst<5.0 or not inventory.remove(item): return false
			thirst = maxf(0.0,thirst-35.0)
			sickness = minf(100.0,sickness+25.0)
		_: return false
	return true

func snapshot() -> Dictionary:
	return {"hp":hp,"hunger":hunger,"thirst":thirst,"fatigue":fatigue,"stamina":stamina,"bleeding":bleeding,"infection":infection,"wetness":wetness,"temperature":temperature,"sickness":sickness,"pain":pain,"trauma":trauma}
