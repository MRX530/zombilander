extends SceneTree
const Inventory = preload("res://scripts/open_world/survival/inventory.gd")
const Survival = preload("res://scripts/open_world/survival/player_survival.gd")
const Supplies = preload("res://scripts/open_world/survivors/supply_sites.gd")
const Crafting = preload("res://scripts/open_world/survival/crafting.gd")
var checks: int = 0
var failures: int = 0
func check(ok: bool,label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+label)
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var model = Survival.new()
	var inventory: Inventory = model.inventory
	var supplies = Supplies.new()
	var p = Vector2(4,4)
	supplies.active["site"] = {"position":p}
	supplies.stores["site"] = {"food":1,"water":2,"wood":8,"scrap":6,"cloth":5}
	check(not model.gathering.collect(inventory,supplies,Vector2(20,20),"site","food"),"distance prevents loot")
	check(model.gathering.collect(inventory,supplies,p,"site","food"),"loot")
	check(inventory.count("food")==3 and supplies.stores["site"].food==0,"shared stock conserved")
	check(not supplies.take("site","food"),"NPC sees same depletion")
	var snapshot: Dictionary = inventory.items.duplicate()
	check(not Crafting.craft(inventory,"reinforced_bat") and inventory.items==snapshot,"failed craft atomic")
	inventory.capacity = inventory.weight()
	check(not model.gathering.collect(inventory,supplies,p,"site","water") and supplies.stores["site"].water==2,"full inventory preserves stock")
	inventory.capacity = 30.0
	for item in ["wood","scrap","cloth"]:
		for i in range(int(supplies.stores["site"][item])):
			check(model.gathering.collect(inventory,supplies,p,"site",item),"gather "+item)
	check(model.act("craft_bandage",p,supplies) and inventory.count("bandage")==2,"craft bandage")
	check(model.act("craft_bat",p,supplies) and model.melee_damage()==45.0,"weapon upgrade changes damage")
	check(not model.act("craft_bat",p,supplies),"unique weapon")
	check(model.act("upgrade",p,supplies) and model.refuge.camps["site"]==1,"build camp")
	check(model.act("upgrade",p,supplies) and model.refuge.camps["site"]==2,"upgrade camp")
	check(not model.act("upgrade",p,supplies),"camp cap")
	model.needs.hunger = 65.0
	model.needs.thirst = 65.0
	check(model.act("food",p,supplies) and model.needs.hunger==20.0,"eat")
	check(model.act("water",p,supplies) and model.needs.thirst==15.0,"drink")
	model.needs.hurt(40.0)
	check(model.act("bandage",p,supplies) and model.needs.hp==85.0,"heal")
	model.needs.fatigue = 60.0
	model.step(0.2,p,supplies,false,false,true,false)
	check(model.needs.fatigue>=60.0,"unsafe rest denied")
	model.step(0.2,p,supplies,false,false,true,true)
	check(model.needs.fatigue<60.0,"camp rest")
	model.needs.stamina = 9.0
	model.step(0.2,p,supplies,true,true,false,true)
	check(not model.needs.can_sprint(),"stamina limits sprint")
	model.needs.hunger = 100.0
	var hp: float = model.needs.hp
	model.step(0.2,p,supplies,false,false,false,true)
	check(model.needs.hp<hp,"starvation damage")
	check(model.snapshot().camps["site"]==2 and model.snapshot().inventory.items.reinforced_bat==1,"snapshot")
	var armory = Survival.new()
	armory.inventory.capacity = 40.0
	armory.inventory.add("wood",8)
	armory.inventory.add("scrap",8)
	armory.inventory.add("cloth",4)
	check(armory.act("craft_axe",p,supplies) and armory.equipped=="axe" and armory.melee_damage()==50.0,"craft and equip axe")
	check(armory.act("craft_spear",p,supplies) and armory.weapon_profile().reach>2.0,"spear range")
	check(armory.act("equip_bat",p,supplies) and armory.melee_damage()==30.0,"switch back to bat")
	check(armory.act("equip_axe",p,supplies) and armory.snapshot().equipped=="axe","save equipped weapon")
	var scene = load("res://scenes/open_world_exploration.tscn").instantiate()
	root.add_child(scene)
	scene.set_physics_process(false)
	check(scene.survival!=null and scene.survival_hud!=null and scene.camp_visuals!=null,"scene integration")
	scene.queue_free()
	await process_frame
	print("Open world survival: %d checks, %d failures" % [checks,failures])
	quit(0 if failures==0 else 1)
