extends SceneTree
const Survival = preload("res://scripts/open_world/survival/player_survival.gd")
const Supplies = preload("res://scripts/open_world/survivors/supply_sites.gd")
var failures: int = 0
func check(ok: bool,label: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: "+label)
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var model = Survival.new()
	var supplies = Supplies.new()
	var pos = Vector2(4,4)
	supplies.active["camp"] = {"position":pos}
	supplies.stores["camp"] = {"food":0,"water":0,"wood":0,"scrap":0,"cloth":0}
	model.refuge.camps["camp"] = 2
	model.inventory.capacity = 60.0
	model.inventory.add("wood",8)
	model.inventory.add("scrap",5)
	model.inventory.add("seeds",1)
	model.inventory.add("water",10)
	model.act("build_storage",pos,supplies)
	model.act("build_garden",pos,supplies)
	var before: int = model.inventory.count("water")
	for i in range(1000):
		model.act("store_water",pos,supplies)
		model.act("take_water",pos,supplies)
	check(model.inventory.count("water")==before and model.campsystems.records["camp"].stock.is_empty(),"1000 storage transfers conserve stock")
	check(model.act("plant",pos,supplies) and model.act("water_crop",pos,supplies),"plant and water")
	for i in range(7200):
		model.step(0.25,pos,supplies,false,false,true,true,2,12.0)
		if model.needs.hunger>=40.0: model.needs.hunger = 15.0
		if model.needs.thirst>=40.0: model.needs.thirst = 15.0
	check(model.act("harvest",pos,supplies) and not model.act("harvest",pos,supplies),"mature harvest one time")
	check(model.needs.hp>0.0 and is_finite(model.needs.temperature),"long survival state remains valid")
	check(model.campsystems.records.size()==1,"no per-tick camp growth")
	check(model.inventory.weight()<=model.inventory.capacity,"weight invariant")
	print("Survival stress: %d failures" % failures)
	quit(0 if failures==0 else 1)
