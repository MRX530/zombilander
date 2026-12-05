extends RefCounted
const IDS=["vinish_diner","vinish_storefront","vinish_warehouse"]
const ITEMS={
	"vinish_fuel":{"file":"abandoned-gas-station","kind":"shop","size":Vector3(16.40,9.38,12.00),"scales":[0.85,0.80,0.72,0.65]},
	"vinish_diner":{"file":"abandoned-diner","kind":"shop","size":Vector3(15.80,6.89,8.22),"scales":[0.80,0.72,0.65]},
	"vinish_storefront":{"file":"abandoned-storefront","kind":"shop","size":Vector3(8.20,8.45,13.12),"scales":[0.80,0.72,0.65]},
	"vinish_warehouse":{"file":"derelict-warehouse","kind":"warehouse","size":Vector3(16.87,7.52,17.21),"scales":[0.72,0.65,0.60]}
}
static func asset_path(id:String)->String:
	if not ITEMS.has(id):return ""
	return "res://assets/models/external_trial/"+str(ITEMS[id].file)+".glb"
