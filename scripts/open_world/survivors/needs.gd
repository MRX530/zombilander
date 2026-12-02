extends RefCounted
## Values are needs (0 satisfied, 100 critical), not health meters.
static func advance(actor: Dictionary,dt: float) -> void:
	actor.hunger = minf(100.0,float(actor.hunger)+dt*0.38)
	actor.thirst = minf(100.0,float(actor.thirst)+dt*0.55)
	actor.fatigue = minf(100.0,float(actor.fatigue)+dt*(0.65 if actor.task=="flee" or actor.task=="fight" else 0.28))
	if actor.hunger>=100.0 or actor.thirst>=100.0:
		actor.hp = maxf(0.0,float(actor.hp)-dt*0.8)

static func consume(actor: Dictionary) -> void:
	if actor.thirst>=55.0 and actor.water>0:
		actor.water -= 1
		actor.thirst = maxf(0.0,float(actor.thirst)-45.0)
	if actor.hunger>=55.0 and actor.food>0:
		actor.food -= 1
		actor.hunger = maxf(0.0,float(actor.hunger)-45.0)

static func rest(actor: Dictionary,dt: float) -> void:
	actor.fatigue = maxf(0.0,float(actor.fatigue)-dt*8.0)
