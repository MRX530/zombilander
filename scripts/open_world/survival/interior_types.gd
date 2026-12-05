extends RefCounted
## Specialties are derived from the existing site. They never change the
## building identifier, exterior footprint, or saved stock.
const LABELS := {
	"house":"Casa",
	"shop":"Colmado",
	"pharmacy":"Farmacia",
	"hardware":"Ferretería",
	"warehouse":"Almacén",
	"clinic":"Clínica"
}

static func classify(building: Dictionary) -> String:
	var kind: String = building.kind
	if building.has("external_asset"):
		if building.external_asset=="vinish_hospital":return "clinic"
		return kind
	var zone: String = building.get("zone_id","")
	var roll := posmod(str(building.id).hash(),12)
	match kind:
		"shop":
			if zone=="clinica" or roll==0: return "pharmacy"
			if roll in [1,2,3]: return "hardware"
		"warehouse":
			if zone=="clinica" or roll==0: return "clinic"
	return kind if LABELS.has(kind) else "warehouse"
