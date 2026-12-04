extends RefCounted
## Symmetric, bounded relationships. Unknown groups begin neutral.
const HOSTILE: float = -35.0
const ALLIED: float = 35.0
var relations: Dictionary = {}

static func pair(a: String,b: String) -> String:
	return a+"|"+b if a<b else b+"|"+a

func score(a: String,b: String) -> float:
	if a=="" or b=="": return 0.0
	if a==b: return 100.0
	return float(relations.get(pair(a,b),0.0))

func adjust(a: String,b: String,amount: float) -> float:
	if a=="" or b=="" or a==b: return score(a,b)
	var value: float = clampf(score(a,b)+amount,-100.0,100.0)
	relations[pair(a,b)] = value
	return value

func hostile(a: String,b: String) -> bool:
	return score(a,b)<=HOSTILE

func allied(a: String,b: String) -> bool:
	return a!="" and b!="" and score(a,b)>=ALLIED
