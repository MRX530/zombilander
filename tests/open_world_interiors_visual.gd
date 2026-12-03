extends SceneTree
const Sites = preload("res://scripts/open_world/generation/exploration_sites.gd")
const Interior = preload("res://scripts/open_world/survival/interior_room.gd")
const Furniture = preload("res://scripts/open_world/survival/interior_furniture.gd")
const State = preload("res://scripts/open_world/survival/interior_state.gd")
const Variation = preload("res://scripts/open_world/survival/interior_variation.gd")
const Routes = preload("res://scripts/open_world/survival/interior_routes.gd")
const Inventory = preload("res://scripts/open_world/survival/inventory.gd")
const Levels = preload("res://scripts/open_world/survival/interior_levels.gd")
const Architecture = preload("res://scripts/open_world/generation/building_architecture.gd")
const Detailed = preload("res://scripts/open_world/survival/furniture_detail.gd")
var failures: int = 0
func check(ok: bool,label: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: "+label)
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	for key in Detailed.KEYS:
		var mesh: ArrayMesh = Detailed.model(key)
		check(mesh!=null and mesh.get_surface_count()>=2 and mesh==Detailed.model(key),"detailed shared furniture "+key)
		var triangles: int = 0
		for i in range(mesh.get_surface_count()):
			var arrays: Array = mesh.surface_get_arrays(i)
			triangles += arrays[Mesh.ARRAY_INDEX].size()/3 if arrays[Mesh.ARRAY_INDEX]!=null and arrays[Mesh.ARRAY_INDEX].size()>0 else arrays[Mesh.ARRAY_VERTEX].size()/3
		check(triangles>=500 and triangles<=22000,"bounded detailed geometry "+key)
	if OS.get_environment("REQUIRE_FURNITURE_ASSETS")=="1":
		check(Furniture.complete(),"all twenty original furniture models imported")
	var state = State.new()
	check(state.discover("site",1) and not state.discover("site",2) and state.explored.site==1,"one discovery per actual site")
	var journal = State.new()
	check(journal.restore(state.snapshot(),{"site":{}}) and journal.explored.site==1,"discovery roundtrip")
	check(not journal.restore({"explored":{"unknown":1}},{"site":{}}),"unknown discovery rejected")
	var stock_test: Dictionary = {"food":1,"water":1,"antiseptic":0}
	Sites.stock(stock_test,"pharmacy","intact")
	check(stock_test.antiseptic==2 and stock_test.food==1,"specialized finite initial stock")
	var looted: Dictionary = {"antiseptic":0}
	Sites.stock(looted,"pharmacy","ransacked")
	check(looted.antiseptic<stock_test.antiseptic,"ransacked landmark has reduced reward")
	check(state.fixture("site","bedroom")=="open","old saves default open interior door")
	check(state.operate_fixture("site","bedroom","door_toggle") and state.fixture("site","bedroom")=="closed","close interior door")
	check(state.operate_fixture("site","bedroom","door_bar") and not state.operate_fixture("site","bedroom","door_toggle"),"barred door cannot toggle")
	check(state.operate_fixture("site","bedroom","door_force") and not state.operate_fixture("site","bedroom","door_toggle"),"broken door stays broken")
	check(state.operate_fixture("site","window_left","door_force"),"window damage persists")
	var restored = State.new()
	check(restored.restore(state.snapshot(),{"site":{}}) and restored.fixture("site","bedroom")=="broken" and restored.fixture("site","window_left")=="broken","fixture save roundtrip")
	check(restored.restore({"doors":{},"searched":{}},{"site":{}}) and restored.fixture("site","bedroom")=="open","legacy save compatible")
	check(not restored.restore({"fixtures":{"site":{"unknown":"broken"}}},{"site":{}}),"invalid fixture rejected")
	var owned = State.new()
	var inventory = Inventory.new()
	inventory.items.wood = 4
	inventory.items.cloth = 1
	inventory.items.scrap = 1
	check(owned.occupation.claim_player("home",inventory),"player claims empty building")
	check(not owned.occupation.claim_player("home",inventory) and inventory.count("wood")==2,"claim transactional")
	check(owned.occupation.reinforce("home",inventory,owned),"reinforce closed refuge")
	check(owned.door("home")=="barred" and owned.occupation.strength("home")==3 and inventory.count("wood")==0,"barricade materials conserved")
	check(owned.operate("home","door_force",false) and owned.door("home")=="barred" and owned.occupation.strength("home")==2,"first force weakens barricade")
	var occupied_save = State.new()
	check(occupied_save.restore(owned.snapshot(),{"home":{}}) and occupied_save.occupation.strength("home")==2,"occupation and barricade persisted")
	check(occupied_save.operate("home","door_force",false) and occupied_save.operate("home","door_force",false) and occupied_save.door("home")=="broken","third force breaks barricade")
	var hostile: Callable = func(_a: String,_b: String) -> bool: return true
	check(owned.occupation.observe("store",{"faction:a":true},{"faction:a":true},2.0,hostile),"resident claims building")
	for i in range(5): check(not owned.occupation.observe("store",{"faction:b":true},{},2.0,hostile),"capture requires duration")
	check(owned.occupation.observe("store",{"faction:b":true},{},2.0,hostile) and owned.occupation.owner("store")=="faction:b","hostile faction capture")
	check(not owned.occupation.observe("home",{"faction:b":true},{},2.0,hostile),"player refuge protected from silent capture")
	check(not occupied_save.restore({"occupation":{"home":{"owner":"player","strength":3,"challenger":"","seconds":0.0}}},{"home":{}}),"invalid unbarred reinforcement rejected")
	var levels: Array[int] = Levels.available("clinic","clinic_test",194)
	check(levels==[-1,0,1,2] and Levels.adjacent(levels,0,-1)==-1 and Levels.adjacent(levels,2,1)==2,"bounded stable floor graph")
	var saved_levels = State.new()
	check(saved_levels.operate_fixture("site","window_upper_left","door_force") and saved_levels.fixture("site","window_left")=="closed","upper window independent")
	check(restored.restore(saved_levels.snapshot(),{"site":{}}) and restored.fixture("site","window_upper_left")=="broken","upper fixture persists")
	for level in levels:
		var floor = Interior.new()
		root.add_child(floor)
		floor.setup_level(Vector3(0,60+float(level)*Levels.HEIGHT,0),"clinic","clinic_test",194,level)
		var floor_routes = Routes.new()
		floor_routes.update(floor)
		check(floor.stair_landing.is_finite() and floor_routes.free_point(floor.stair_landing),"accessible stair landing "+str(level))
		check(floor.near_stairs(floor.to_global(Vector3(floor.stair_landing.x,0.15,floor.stair_landing.y))),"stair interaction in reach")
		var landing: Vector2 = Levels.spawn(floor,floor_routes,floor.stair_landing,func(_p: Vector2) -> bool: return false)
		check(landing.is_finite() and floor_routes.free_point(landing),"safe floor arrival")
		check(not Levels.spawn(floor,floor_routes,floor.stair_landing,func(_p: Vector2) -> bool: return true).is_finite(),"occupied landing rejects transition")
		if level!=0:
			check(not floor.near_exit(floor.to_global(Vector3(0,0.15,3.45))),"no exterior exit above/below ground")
			check(floor.containers.size()==1 and State.SLOTS.has(floor.containers[0].slot),"stable shared building stock slot")
		floor.free()
	for facing in [Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT,Vector2.UP]:
		var descriptor: Dictionary = {"id":"compact","kind":"house","footprint":Vector2(5,6),"height":3.0,"facing":facing,"variant":0}
		var profile: Dictionary = Architecture.describe(descriptor)
		check(is_equal_approx(profile.width,6.0 if absf(facing.x)>0.5 else 5.0),"facade width follows orientation")
		check(not Architecture.levels(profile,false).has(1),"low building cannot have upper storey")
		var fitted = Interior.new()
		root.add_child(fitted)
		fitted.setup_architecture(Vector3(0,60,0),"house","compact",194,0,profile,true)
		var fitted_routes = Routes.new()
		fitted_routes.update(fitted)
		check(is_equal_approx(fitted.room_width,profile.width) and is_equal_approx(fitted.room_depth,profile.depth),"actual footprint in metres")
		check(fitted_routes.free_point(fitted.entry_point()),"clear real entry")
		check(fitted.stair_landing.is_finite(),"compact landing available")
		check(fitted.containers.size()==3 and fitted.fixture_nodes.has("window_left"),"ground slots and facade preserved")
		var finishes: Dictionary = {}
		for child in fitted.get_children():
			if child.has_meta("floor_finish"): finishes[child.get_meta("floor_finish")] = true
		check(finishes.has("ceramic") and finishes.has("wood") and fitted.zones.size()==3,"house has separate kitchen, bedroom and living finishes")
		fitted.set_fixture("window_left","closed")
		check(fitted.fixture_nodes.window_left.leaf.visible and not fitted.fixture_nodes.window_left.recess.visible,"closed window shows glass not dark backing")
		fitted.set_fixture("window_left","broken")
		check(not fitted.fixture_nodes.window_left.leaf.visible and fitted.fixture_nodes.window_left.recess.visible,"broken window exposes recess")
		fitted.refresh_atmosphere(12.0,0,2)
		var day_fill: float = fitted.atmosphere.fill.light_energy
		fitted.refresh_atmosphere(0.0,0,2)
		check(day_fill>=1.0 and fitted.atmosphere.fill.light_energy<day_fill*0.65,"readable daylight and distinct night")
		check(is_equal_approx(fitted.fixture_nodes.window_left.at.x,-float(profile.window_offset)),"facade opening offset matches")
		check(is_equal_approx(fitted.fixture_nodes.kitchen.at.x,fitted.fixture_nodes.kitchen.shape.get_parent().position.x),"door visual and collision share local orientation")
		fitted.free()
	var pilot: Dictionary = Architecture.describe({"id":"pilot","kind":"house","footprint":Vector2(10,12),"height":7.1,"facing":Vector2.DOWN,"variant":4,"scale_v3":true})
	check(Architecture.levels(pilot,true)==[-1,0,1] and Architecture.elevation(pilot,1)<pilot.wall_height,"pitched roof has no roof terrace")
	var plans: Dictionary = {}
	for i in range(100):
		var site: String = "building_%d"%i
		var v: Dictionary = Variation.describe(194,site)
		check(v==Variation.describe(194,site),"stable identity "+site)
		plans[v.plan] = true
	check(plans.size()==4,"four identity-derived plans available")
	for kind in ["house","shop","pharmacy","hardware","warehouse","clinic"]:
		var baseline: Dictionary = {}
		for plan in range(Variation.PLAN_COUNT):
			var room = Interior.new()
			root.add_child(room)
			room.setup(Vector3(0,60,0),kind,"test_"+kind,194,plan)
			check(room.containers.size()==3 and room.room_kind==kind,"three preserved slots "+kind)
			check(room.zones.size()>=2,"distinct room zones "+kind)
			check(room.atmosphere.windows.size()==2 and room.atmosphere.marks.size()==3,"bounded interior art "+kind)
			check(room.atmosphere.mark_positions.size()<=28,"bounded floor wear")
			room.refresh_atmosphere(12.0,0,2)
			var daylight: float = room.atmosphere.windows[0].light_energy
			room.refresh_atmosphere(0.0,0,2)
			check(room.atmosphere.windows[0].light_energy<daylight,"night is darker")
			room.set_fixture("window_left","barred")
			room.refresh_atmosphere(12.0,0,2)
			check(room.atmosphere.windows[0].light_energy<daylight,"boarded window dims light")
			room.set_fixture("window_left","open")
			room.refresh_atmosphere(12.0,0,2)
			check(room.atmosphere.windows[0].light_energy>daylight,"open window admits light")
			check(room.atmosphere.windows[0].shadow_enabled and not room.atmosphere.windows[1].shadow_enabled,"one shadowed interior light")
			room.refresh_atmosphere(12.0,0,0)
			check(not room.atmosphere.windows[0].shadow_enabled,"low profile no local shadows")
			room.set_fixture("window_left","closed")
			if OS.get_environment("REQUIRE_FURNITURE_ASSETS")=="1":
				check(room.authored_count>=3,"authored furniture "+kind)
			for entry in room.containers:
				check(State.SLOTS.has(entry.slot),"stable saved slot")
				check(entry.label.get_parent().get_child(0) is StaticBody3D,"original collision retained")
			room.highlight(room.containers[0])
			check(room.containers[0].label.visible and not room.containers[1].label.visible,"only nearby label visible")
			room.highlight({})
			check(not room.containers[0].label.visible,"hide distant label")
			room.set_door("open")
			await physics_frame
			check(room.door_shape.disabled,"door still opens")
			await physics_frame
			check_access(room)
			check(room.fixture_nodes.has("window_left") and room.fixture_nodes.has("window_right"),"window states present")
			room.set_fixture("window_left","broken")
			check(not room.fixture_nodes.window_left.leaf.visible and room.fixture_nodes.window_left.fragments[0].visible,"window fragments appear")
			for id in room.fixture_nodes:
				if id.begins_with("window_"): continue
				room.set_fixture(id,"closed")
				await physics_frame
				check(not room.fixture_nodes[id].shape.disabled,"closed interior door solid "+id)
				room.set_fixture(id,"broken")
				await physics_frame
				check(room.fixture_nodes[id].shape.disabled and not room.fixture_nodes[id].leaf.visible,"broken door cleared "+id)
			var signature: Dictionary = {}
			for entry in room.containers: signature[entry.slot] = {"position":entry.at,"items":entry.items}
			if plan==0: baseline = signature
			elif plan==1:
				for slot in baseline:
					check(signature[slot].position==Variation.point(baseline[slot].position,1),"mirrored slot "+slot)
			for slot in baseline: check(signature.has(slot) and signature[slot].items==baseline[slot].items,"preserved loot identity "+slot)
			room.free()
	var damaged = Interior.new()
	root.add_child(damaged)
	damaged.setup(Vector3.ZERO,"house","damage_test",194,0)
	var routes = Routes.new()
	routes.update(damaged)
	var before: int = routes.rebuilds
	var initial: Rect2 = damaged.damage.live_rect("coffee_table")
	var nobody: Array[Vector2] = []
	var moved: bool = false
	for dir in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
		if damaged.damage.push(damaged,"coffee_table",dir,nobody):
			moved = true
			break
	check(moved and damaged.damage.live_rect("coffee_table")!=initial,"furniture moves into clear space")
	routes.update(damaged)
	check(routes.rebuilds>before,"moving furniture invalidates routes")
	check(not damaged.damage.push(damaged,"coffee_table",Vector2.ZERO,nobody),"zero push rejected")
	for i in range(3): check(damaged.damage.strike(damaged,"coffee_table"),"furniture damage")
	await physics_frame
	check(not damaged.damage.props.coffee_table.node.visible and damaged.damage.props.coffee_table.node.get_child(0).get_child(0).disabled,"destroyed furniture loses collision")
	check(not damaged.damage.strike(damaged,"coffee_table"),"no repeated destruction")
	var damage_state = State.new()
	damage_state.set_prop("site","coffee_table",damaged.damage.record("coffee_table"))
	var loaded = State.new()
	check(loaded.restore(damage_state.snapshot(),{"site":{}}),"damage save roundtrip")
	var reopened = Interior.new()
	root.add_child(reopened)
	reopened.setup(Vector3(20,0,0),"house","damage_test",194,0)
	check(reopened.damage.restore(reopened,loaded.furniture_damage.site),"apply stored damage")
	check(reopened.damage.record("coffee_table")==damaged.damage.record("coffee_table") and not reopened.damage.props.coffee_table.node.visible,"destruction persists on reentry")
	check(not loaded.restore({"furniture_damage":{"site":{"coffee_table":{"offset":Vector2i(100,0),"hits":0}}}},{"site":{}}),"invalid offset rejected")
	reopened.set_fixture("window_left","broken")
	check(reopened.fixture_nodes.window_left.glass[0].visible,"broken glass debris visible")
	damaged.free()
	reopened.free()
	print("Interior visuals: %d failures"%failures)
	quit(0 if failures==0 else 1)

## Flood-fill the actual collision footprints with the player's 0.31m capsule
## plus a small safety margin. Test accessible container faces, not centres.
func reachable(room: Node3D) -> Dictionary:
	var seen: Dictionary = {}
	var queue: Array[Vector2i] = [Vector2i(0,6)]
	var step: float = 0.25
	var radius: float = 0.34
	var index: int = 0
	while index<queue.size():
		var cell: Vector2i = queue[index]
		index += 1
		if seen.has(cell): continue
		seen[cell] = false
		var p: Vector2 = Vector2(cell)*step
		if absf(p.x)>room.room_width*0.5-radius or absf(p.y)>4.0-radius: continue
		var blocked: bool = false
		for rect in room.solid_footprints:
			if rect.grow(radius).has_point(p):
				blocked = true
				break
		if blocked: continue
		seen[cell] = true
		for offset in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			if not seen.has(cell+offset): queue.append(cell+offset)
	return seen

func check_access(room: Node3D) -> void:
	var cells: Dictionary = reachable(room)
	for entry in room.containers:
		var accessible: bool = false
		for cell in cells:
			if not cells[cell]: continue
			var p: Vector2 = Vector2(cell)*0.25
			var center = Vector2(entry.at.x,entry.at.z)
			if p.distance_to(center)>2.6: continue
			var nearest: Dictionary = room.nearest(room.to_global(Vector3(p.x,0,p.y)))
			if nearest.get("slot","")==entry.slot:
				accessible = true
				break
		check(accessible,"reachable "+room.room_kind+"/"+entry.slot+"/plan "+str(room.variation.plan))
	for region in room.zones:
		var accessible: bool = false
		for cell in cells:
			if cells[cell] and region.rect.has_point(Vector2(cell)*0.25):
				accessible = true
				break
		check(accessible,"walkable room "+room.room_kind+"/"+region.title+"/plan "+str(room.variation.plan))
