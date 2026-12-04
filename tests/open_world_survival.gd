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
	var unique_snapshot: Dictionary = inventory.snapshot()
	check(not inventory.add("reinforced_bat") and inventory.snapshot()==unique_snapshot,"all inventory transactions enforce unique weapons atomically")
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
	check(armory.act("craft_axe",p,supplies) and armory.equipped=="axe" and armory.melee_damage()==62.0,"craft and equip axe")
	check(armory.act("craft_spear",p,supplies) and armory.weapon_profile().reach>2.0,"spear range")
	check(armory.act("equip_bat",p,supplies) and armory.melee_damage()==30.0,"switch back to bat")
	check(armory.act("equip_axe",p,supplies) and armory.snapshot().equipped=="axe","save equipped weapon")
	# Balance: a fresh axe trades speed and reach for a standard zombie kill;
	# the starter bat still requires multiple committed contacts.
	check(armory.melee_damage()>=60.0,"fresh axe differentiates from starter bat")
	var starter = Survival.new()
	for i in range(2400): starter.needs.step(0.25,false,false,false)
	check(starter.needs.hunger<50.0 and starter.needs.thirst<60.0 and starter.needs.hp==100.0,"ten minute starter orientation without deprivation damage")
	starter.needs.thirst = 100.0
	for i in range(240): starter.needs.step(0.25,false,false,false)
	check(starter.needs.hp>80.0 and starter.needs.hp<90.0,"dehydration remains dangerous but permits recovery")
	var wounded = Survival.new()
	wounded.needs.zombie_wound(20.0)
	check(wounded.needs.hp==80.0 and wounded.needs.bleeding>0.0 and wounded.needs.infection>0.0,"zombie wounds create persistent conditions")
	check(wounded.needs.use(wounded.inventory,"bandage") and wounded.needs.bleeding==0.0,"bandage stops bleeding")
	wounded.inventory.add("antiseptic")
	check(wounded.needs.use(wounded.inventory,"antiseptic") and wounded.needs.infection==0.0,"treat infection")
	wounded.inventory.add("dirty_water")
	check(wounded.needs.use(wounded.inventory,"dirty_water") and wounded.needs.sickness>0.0,"unsafe water illness")
	for i in range(40): wounded.step(0.25,p,supplies,false,false,false,true,3,2.0)
	check(wounded.needs.wetness>0.0 and wounded.needs.temperature<36.8,"weather affects wetness and body temperature")
	wounded.refuge.camps["site"] = 2
	wounded.inventory.add("wood",3)
	wounded.inventory.add("raw_meat")
	check(wounded.act("cook_meat",p,supplies) and wounded.inventory.count("cooked_meat")==1,"camp cooks food")
	check(wounded.act("make_charcoal",p,supplies),"camp makes charcoal")
	wounded.inventory.add("dirty_water")
	check(wounded.act("purify_water",p,supplies) and wounded.inventory.count("dirty_water")==0,"camp purifies water")
	for i in range(40): wounded.step(0.25,p,supplies,false,false,true,true,3,2.0)
	check(wounded.act("collect_rain",p,supplies) and not wounded.act("collect_rain",p,supplies),"rain collection needs refill time")
	var nature = wounded.nature
	var cell = Vector2i.ZERO
	nature.record_hunt("animal:0:0:0",Vector2(4,4),"pig")
	var carcass = {"id":"animal:0:0:0","cell":cell,"kind":"carcass","item":"raw_meat"}
	for i in range(3): check(nature.collect(wounded.inventory,carcass),"harvest finite carcass")
	check(not nature.collect(wounded.inventory,carcass),"carcass depleted")
	var herb = {"id":"herb:0:0:0","cell":cell,"kind":"herb","item":"herbs"}
	check(nature.collect(wounded.inventory,herb) and not nature.collect(wounded.inventory,herb),"herbs cannot be gathered twice")
	var base = Survival.new()
	base.inventory.capacity = 100.0
	base.refuge.camps["site"] = 2
	for item in ["wood","scrap","cloth","water","seeds","fuel"]: base.inventory.add(item,10)
	for module in ["storage","garden","coop"]: check(base.act("build_"+module,p,supplies),"build "+module)
	check(base.act("store_wood",p,supplies) and base.act("take_wood",p,supplies),"storage roundtrip")
	check(base.act("plant",p,supplies) and base.act("water_crop",p,supplies) and not base.act("harvest",p,supplies),"crop takes time")
	base.survival_time += 181.0
	check(base.act("harvest",p,supplies),"harvest matured crop")
	check(base.campsystems.accept_chicken("site") and base.act("feed_chickens",p,supplies),"chicken feed")
	base.survival_time += 121.0
	check(base.act("collect_eggs",p,supplies),"egg production")
	base.wear_weapon()
	check(base.durability.bat<100.0 and base.melee_damage()<30.0,"weapon wears")
	base.needs.zombie_wound(20.0)
	check(base.needs.trauma>0.0 and base.needs.pain>0.0,"severe injury")
	check(base.act("profession_medic",p,supplies) and base.level("medicine")==3 and not base.act("profession_hunter",p,supplies),"one permanent profession")
	check(base.act("craft_splint",p,supplies) and base.act("splint",p,supplies) and base.needs.trauma==0.0,"splint treats trauma")
	base.inventory.add("scrap",15)
	base.inventory.add("wood",3)
	base.inventory.add("cloth",3)
	check(base.transport.restore_vehicle(base.inventory,p),"restore one vehicle")
	check(not base.transport.restore_vehicle(base.inventory,p),"unique vehicle")
	check(base.transport.refuel(base.inventory) and base.transport.speed_factor()>1.0,"fuel enables transport")
	var fuel: float = base.transport.fuel
	base.transport.travel(10.0)
	check(base.transport.fuel<fuel and base.transport.condition<100.0,"travel uses fuel and condition")
	var scene = load("res://scenes/open_world_exploration.tscn").instantiate()
	root.add_child(scene)
	scene.set_physics_process(false)
	check(scene.survival!=null and scene.survival_hud!=null and scene.camp_visuals!=null,"scene integration")
	scene.queue_free()
	await process_frame
	print("Open world survival: %d checks, %d failures" % [checks,failures])
	quit(0 if failures==0 else 1)
