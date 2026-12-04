extends RefCounted
## A trade transfers existing inventory only; both parties must benefit.
static func exchange(a: Dictionary,b: Dictionary) -> bool:
	if a.position.distance_to(b.position)>2.4: return false
	if a.water==0 and a.food>=2 and b.food==0 and b.water>=2:
		a.food -= 1
		b.food += 1
		b.water -= 1
		a.water += 1
		return true
	if b.water==0 and b.food>=2 and a.food==0 and a.water>=2:
		b.food -= 1
		a.food += 1
		a.water -= 1
		b.water += 1
		return true
	return false

static func complementary(a: Dictionary,b: Dictionary) -> bool:
	return (a.water==0 and a.food>=2 and b.food==0 and b.water>=2) or (b.water==0 and b.food>=2 and a.food==0 and a.water>=2)
