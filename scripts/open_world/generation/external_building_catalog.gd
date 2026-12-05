extends RefCounted
const IDS=["vinish_diner","vinish_storefront","vinish_warehouse"]
const C4_IDS=["vinish_school","vinish_hospital","vinish_motel","vinish_factory","vinish_apartments","vinish_shack","vinish_modern","vinish_bungalow","vinish_cottage","vinish_container"]
const ITEMS={
	"vinish_school":{"file":"abandoned-school","kind":"shop","size":Vector3(20.89,8.58,14.2),"scales":[0.85,0.75,0.68,0.6],"slot":11,"upper":true,"weather":false},
	"vinish_hospital":{"file":"abandoned-hospital","kind":"shop","size":Vector3(26.2,12.21,16.1),"scales":[0.8,0.72,0.65,0.6],"slot":12,"upper":true,"weather":false},
	"vinish_motel":{"file":"abandoned-motel","kind":"shop","size":Vector3(24.02,8.62,12),"scales":[0.85,0.75,0.68,0.6],"slot":13,"upper":false,"weather":false},
	"vinish_factory":{"file":"abandoned-factory","kind":"warehouse","size":Vector3(21.23,18.97,14.97),"scales":[0.85,0.75,0.68,0.6],"slot":14,"upper":false,"weather":false},
	"vinish_apartments":{"file":"abandoned-apartment-block","kind":"house","size":Vector3(14.23,14.86,12.76),"scales":[0.92,0.85,0.78,0.72],"slot":15,"upper":true,"weather":false},
	"vinish_shack":{"file":"collapsed-shack","kind":"house","size":Vector3(7.73,3.67,5.66),"scales":[1,0.95,0.85],"slot":16,"upper":false,"weather":false},
	"vinish_modern":{"file":"modern-house","kind":"house","size":Vector3(12.8,6.97,11),"scales":[0.95,0.9,0.82,0.75],"slot":17,"upper":true,"weather":true},
	"vinish_bungalow":{"file":"bungalow","kind":"house","size":Vector3(16.39,6.64,12.21),"scales":[0.95,0.85,0.78,0.72],"slot":18,"upper":false,"weather":true},
	"vinish_cottage":{"file":"stone-cottage","kind":"house","size":Vector3(8.8,7.34,6.78),"scales":[1,0.95,0.85],"slot":19,"upper":false,"weather":true},
	"vinish_container":{"file":"container-home","kind":"house","size":Vector3(14.82,5.5,6.49),"scales":[0.95,0.9,0.82,0.75],"slot":20,"upper":false,"weather":true},
	"vinish_fuel":{"file":"abandoned-gas-station","kind":"shop","size":Vector3(16.40,9.38,12.00),"scales":[0.85,0.80,0.72,0.65]},
	"vinish_diner":{"file":"abandoned-diner","kind":"shop","size":Vector3(15.80,6.89,8.22),"scales":[0.80,0.72,0.65]},
	"vinish_storefront":{"file":"abandoned-storefront","kind":"shop","size":Vector3(8.20,8.45,13.12),"scales":[0.80,0.72,0.65]},
	"vinish_warehouse":{"file":"derelict-warehouse","kind":"warehouse","size":Vector3(16.87,7.52,17.21),"scales":[0.72,0.65,0.60]}
}
static func asset_path(id:String)->String:
	if not ITEMS.has(id):return ""
	return "res://assets/models/external_trial/"+str(ITEMS[id].file)+".glb"
