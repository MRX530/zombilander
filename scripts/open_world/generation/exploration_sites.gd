extends RefCounted
## Stable identities for existing buildings, without extra NPCs or parcels.
const Types = preload("res://scripts/open_world/survival/interior_types.gd")
const PROFILES := {
	"first_aid":{"label":"Puesto de primeros auxilios","sign":"PRIMEROS AUXILIOS","hint":"Hay restos de material de curación.","goods":{"antiseptic":3,"cloth":2,"herbs":1},"slot":"medical_locker"},
	"pharmacy":{"label":"Farmacia comunitaria","sign":"FARMACIA","hint":"Busca en los estantes de medicamentos.","goods":{"antiseptic":2,"herbs":2},"slot":"medicine"},
	"workshop":{"label":"Taller de mantenimiento","sign":"TALLER","hint":"Quedan cajas de herramientas.","goods":{"scrap":4,"wood":2,"fuel":1},"slot":"fasteners"},
	"distribution":{"label":"Depósito de distribución","sign":"DEPÓSITO","hint":"Quedan materiales de carga y almacenamiento.","goods":{"fuel":3,"scrap":3,"water":2},"slot":"dispatch"},
	"grocer":{"label":"Colmado de barrio","sign":"COLMADO","hint":"Revisa las neveras y estantes.","goods":{"food":3,"water":3},"slot":"cooler"},
	"evacuation":{"label":"Vivienda de evacuación","sign":"","hint":"Hay pertenencias abandonadas; alguien salió con prisa.","goods":{"cloth":2,"food":1},"slot":"wardrobe"},
	"rural":{"label":"Vivienda agrícola","sign":"","hint":"Quedan materiales de cultivo.","goods":{"seeds":3,"wood":2},"slot":"pantry"}
}
static func key(building: Dictionary) -> String:
	var interior: String = Types.classify(building)
	match interior:
		"clinic": return "first_aid"
		"pharmacy": return "pharmacy"
		"hardware": return "workshop"
		"warehouse": return "distribution" if building.kind=="warehouse" else ""
		"shop": return "grocer"
		"house":
			if posmod(hash([building.id,0x18e3]),100)<10:
				return "rural" if building.get("zone_id","") in ["pastos","cana","periferia"] else "evacuation"
	return ""

static func profile(building: Dictionary) -> Dictionary:
	return PROFILES.get(key(building),{})

static func stock(values: Dictionary,landmark: String,history: String) -> void:
	var data: Dictionary = PROFILES.get(landmark,{})
	for item in data.get("goods",{}):
		var amount: int = data.goods[item]
		if history=="ransacked": amount = floori(float(amount)*0.35)
		elif history=="evacuated": amount = floori(float(amount)*0.65)
		values[item] = int(values.get(item,0))+amount

static func label(landmark: String) -> String:
	return PROFILES.get(landmark,{}).get("label","")

static func hint(landmark: String) -> String:
	return PROFILES.get(landmark,{}).get("hint","")
