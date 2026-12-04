extends RefCounted
const State = preload("res://scripts/open_world/persistence/chunk_state.gd")
const MAX_HP: float = 60.0
const REACH: float = 1.45
const WINDUP: float = 0.40
const RECOVERY: float = 1.0
const DAMAGE: float = 12.0
const MELEE_REACH: float = 2.0
const MELEE_DAMAGE: float = 30.0

static func hurt(state: State,cell: Vector2i,id: String,amount: float) -> bool:
	if not is_finite(amount) or amount<=0.0 or not state.active.has(cell) or not state.active[cell].zombies.has(id): return false
	var actor: Dictionary = state.active[cell].zombies[id]
	var hp: float = maxf(0.0,float(actor.get("hp",MAX_HP))-amount)
	if hp<=0.0: return state.kill(cell,id)
	actor["hp"] = hp
	state.dirty[cell] = true
	return true

static func tick_attack(actor: Dictionary,target: Vector2,dt: float,line_clear: Callable,allow_start: bool = true) -> Dictionary:
	var p: Vector2 = actor.position
	var cooldown: float = maxf(0.0,float(actor.get("cooldown",0.0))-dt)
	var windup: float = float(actor.get("windup",0.0))
	var damage: float = 0.0
	var started: bool = false
	var close: bool = target.is_finite() and p.distance_to(target)<=REACH and bool(line_clear.call(p,target))
	if windup>0.0:
		windup = maxf(0.0,windup-dt)
		if windup<=0.0:
			if close: damage = DAMAGE
			cooldown = RECOVERY
	elif close and cooldown<=0.0 and allow_start:
		windup = WINDUP
		started = true
	actor["windup"] = windup
	actor["cooldown"] = cooldown
	return {"damage":damage,"started":started,"hold":windup>0.0 or (close and allow_start)}

static func melee(state: State,origin: Vector2,direction: Vector2,line_clear: Callable,amount: float = MELEE_DAMAGE,hit_info: Dictionary = {},reach: float = MELEE_REACH,excluded: Dictionary = {}) -> String:
	if direction.length_squared()<0.001: return ""
	var selected: String = ""
	var selected_cell = Vector2i.ZERO
	var best: float = clampf(reach,0.1,3.0)+0.001
	for cell in state.active:
		for id in state.active[cell].zombies:
			if excluded.has(id): continue
			var actor: Dictionary = state.active[cell].zombies[id]
			var offset: Vector2 = actor.position-origin
			var distance: float = offset.length()
			if distance>=best or (distance>0.01 and direction.normalized().dot(offset.normalized())<0.3): continue
			if not bool(line_clear.call(origin,actor.position)): continue
			best = distance
			selected = id
			selected_cell = cell
	if selected!="":
		hit_info["position"] = state.active[selected_cell].zombies[selected].position
		hit_info["killed"] = float(state.active[selected_cell].zombies[selected].hp)<=amount
		hurt(state,selected_cell,selected,amount)
	return selected
