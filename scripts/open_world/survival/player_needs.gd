extends RefCounted
const Inventory = preload("res://scripts/open_world/survival/inventory.gd")
var hunger: float = 15.0
var thirst: float = 15.0
var fatigue: float = 5.0
var hp: float = 100.0
var stamina: float = 100.0

func step(delta: float,moving: bool,sprinting: bool,resting: bool,rest_bonus: float = 1.0) -> void:
	var dt: float = clampf(delta,0.0,0.25)
	if hp<=0.0: return
	hunger = minf(100.0,hunger+dt*0.065)
	thirst = minf(100.0,thirst+dt*(0.18 if sprinting and moving else 0.095))
	if resting:
		fatigue = maxf(0.0,fatigue-dt*3.5*rest_bonus)
	else:
		fatigue = minf(100.0,fatigue+dt*(0.16 if sprinting and moving else 0.045))
	if sprinting and moving:
		stamina = maxf(0.0,stamina-dt*18.0)
	else:
		stamina = minf(100.0,stamina+dt*(16.0 if resting else 9.0))
	if hunger>=100.0 or thirst>=100.0: hurt(dt*0.8)

func can_sprint() -> bool:
	return hp>0.0 and stamina>8.0 and fatigue<85.0 and thirst<95.0

func hurt(amount: float) -> void:
	if is_finite(amount) and amount>0.0: hp = maxf(0.0,hp-amount)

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
			if hp>=100.0 or not inventory.remove(item): return false
			hp = minf(100.0,hp+25.0)
		_: return false
	return true

func snapshot() -> Dictionary:
	return {"hp":hp,"hunger":hunger,"thirst":thirst,"fatigue":fatigue,"stamina":stamina}
