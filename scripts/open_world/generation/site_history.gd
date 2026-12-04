extends RefCounted
## Stable history independent of player location. Stock is initialized once.
static func describe(seed_value: int,site: String,_kind: String) -> String:
	var roll: int = posmod(hash([seed_value,site,0x146c]),100)
	if roll<36: return "abandoned"
	if roll<65: return "ransacked"
	if roll<88: return "evacuated"
	return "intact"

static func initial_stock(stock: Dictionary,history: String,kind: String) -> void:
	if history=="ransacked":
		for item in ["food","water","antiseptic","fuel"]:
			stock[item] = floori(float(stock.get(item,0))*0.40)
	elif history=="evacuated":
		for item in ["food","water","cloth"]:
			stock[item] = floori(float(stock.get(item,0))*0.65)
	elif history=="intact":
		stock.food += 2 if kind=="house" else 1
		stock.water += 2
		if kind!="house": stock.scrap += 2

static func label(history: String) -> String:
	return {"abandoned":"Abandonado","evacuated":"Evacuado","ransacked":"Saqueado","intact":"Sin registrar"}.get(history,"")
