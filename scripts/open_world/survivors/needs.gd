extends RefCounted
## Values are needs (0 satisfied, 100 critical), not health meters.
const PlayerNeeds = preload("res://scripts/open_world/survival/player_needs.gd")

# Revision 3 shares the player's time scale; older populations keep their
# original survival rules. No inventory, HP or initial population is granted.
static func advance(actor: Dictionary,dt: float,coherent: bool = false) -> void:
	if coherent:
		var exertion: bool = actor.task in ["fight","flee"]
		var thirst_rate: float = PlayerNeeds.SPRINT_THIRST_RATE if exertion else PlayerNeeds.THIRST_RATE
		# Consume carried resources before applying deprivation on a coarse step.
		consume(actor)
		var onset: float = minf((100.0-float(actor.hunger))/PlayerNeeds.HUNGER_RATE,(100.0-float(actor.thirst))/thirst_rate)
		actor.hunger = minf(100.0,float(actor.hunger)+dt*PlayerNeeds.HUNGER_RATE)
		actor.thirst = minf(100.0,float(actor.thirst)+dt*thirst_rate)
		actor.fatigue = minf(100.0,float(actor.fatigue)+dt*(0.16 if exertion else 0.045))
		consume(actor)
		if actor.hunger>=100.0 or actor.thirst>=100.0:
			actor.hp = maxf(0.0,float(actor.hp)-maxf(0.0,dt-maxf(0.0,onset))*PlayerNeeds.DEPRIVATION_DAMAGE)
		return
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

static func rest(actor: Dictionary,dt: float,coherent: bool = false) -> void:
	actor.fatigue = maxf(0.0,float(actor.fatigue)-dt*(3.5 if coherent else 8.0))

static func preferred_resource(actor: Dictionary) -> String:
	# Prefer the missing resource, not a higher need already covered by stock.
	if actor.water==0 and actor.food>0: return "water"
	if actor.food==0 and actor.water>0: return "food"
	return "water" if actor.thirst>=actor.hunger else "food"

static func urgent_supply(actor: Dictionary) -> bool:
	return (actor.food==0 and actor.hunger>=55.0) or (actor.water==0 and actor.thirst>=55.0)
