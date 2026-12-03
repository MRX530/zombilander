extends SceneTree
const Realistic = preload("res://scripts/open_world/terrain/realistic_assets.gd")
const Palm = preload("res://scripts/open_world/terrain/palm_mesh.gd")
const FX = preload("res://scripts/open_world/environment/visual_fx.gd")
const Conditions = preload("res://scripts/open_world/environment/ambient_conditions.gd")
const Roadside = preload("res://scripts/open_world/terrain/roadside_visual.gd")
const Illustrated = preload("res://scripts/open_world/terrain/illustrated_foliage.gd")
const Nature = preload("res://scripts/open_world/terrain/nature_assets.gd")
const Scenery = preload("res://scripts/open_world/terrain/scenery_assets.gd")
const Photo = preload("res://scripts/open_world/terrain/photographic_surfaces.gd")
const Dressing = preload("res://scripts/open_world/terrain/yard_dressing.gd")
const Height = preload("res://scripts/open_world/terrain/height_field.gd")
const Roads = preload("res://scripts/open_world/generation/road_network.gd")
const VehicleMesh = preload("res://scripts/open_world/terrain/vehicle_mesh.gd")
const UrbanDetail = preload("res://scripts/open_world/terrain/urban_detail.gd")
var failures: int = 0
func check(ok: bool,label: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: "+label)
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	if OS.get_environment("REQUIRE_NATURE_ASSETS")=="1":
		check(Nature.complete(),"all five CC0 assets import and normalize")
		check(Scenery.complete(),"all ten scenery assets import and normalize")
	if Nature.complete():
		for name in Nature.NAMES:
			var mesh: ArrayMesh = Nature.mesh_for(name)
			check(mesh!=null and mesh.get_surface_count()==1 and mesh.surface_get_material(0)!=null,"authored mesh/material "+name)
			check(absf(mesh.get_aabb().position.y)<0.01 and mesh.get_aabb().size.y<=1.001,"grounded normalized asset "+name)
	if OS.get_environment("REQUIRE_REALISTIC_ASSETS")=="1":
		var asset_parent := Node3D.new()
		root.add_child(asset_parent)
		for key in Realistic.KEYS:
			var fitted: Node3D = Realistic.fit(asset_parent,key,Vector3(2,2,3))
			check(fitted!=null,"imported realistic CC0 "+key)
			if fitted!=null:
				check(int(fitted.get_meta("triangles"))>0 and int(fitted.get_meta("triangles"))<=Realistic.MAX_TRIANGLES,"bounded model "+key)
				fitted.free()
		var covered = Roadside.new()
		root.add_child(covered)
		covered.make_vehicle("sports",VehicleMesh.SIZES.sports,3,true)
		check(is_instance_valid(covered.realistic_visual) and covered.get_meta("realistic_replacement","")=="covered_car","parked variant uses authored car")
		if is_instance_valid(covered.realistic_visual):
			check(covered.realistic_visual.visible and not covered.render_parts[0].visible,"exclusive initial detail")
			covered.set_detail(0)
			check(covered.realistic_visual.visible and not covered.render_parts[0].visible,"near replacement")
			covered.set_detail(2)
			check(not covered.realistic_visual.visible and covered.render_parts[0].visible,"far fallback")
		covered.free()
		var furniture = preload("res://scripts/open_world/survival/interior_furniture.gd")
		var table: Node3D = furniture.fit(asset_parent,"table",Vector3(1.1,0.76,0.65))
		check(table!=null and table.get_meta("realistic_asset","")=="wooden_table_02","interiors use imported table")
		if table!=null: table.free()
		var chair: Node3D = furniture.fit(asset_parent,"chair",Vector3(0.48,0.95,0.5))
		check(chair!=null and chair.get_meta("realistic_asset","")=="painted_wooden_chair_02","interiors use imported chair")
		if chair!=null: chair.free()
		asset_parent.free()
	var canopy: ArrayMesh = Illustrated.crown(712)
	var colors: PackedColorArray = canopy.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	check(canopy.get_surface_count()==1 and colors.size()>100 and canopy.get_aabb().size.y>0.8,"sculpted colored canopy mesh")
	check(canopy.surface_get_arrays(0)==Illustrated.crown(712).surface_get_arrays(0),"deterministic shared foliage")
	var palm: ArrayMesh = Palm.build()
	check(palm.get_surface_count()==1 and palm.get_aabb().size.x>0.8,"shared tropical foliage geometry")
	for path in ["wildlife/shepherd","apocalypse/roadside_barrel","apocalypse/roadside_lamp","apocalypse/roadside_barrier"]:
		var scene = load("res://assets/models/"+path+".gltf") as PackedScene
		check(scene!=null,"imported "+path)
	for kind in VehicleMesh.SIZES:
		var car = Roadside.new()
		root.add_child(car)
		var dims: Vector3 = VehicleMesh.SIZES[kind]
		car.make_vehicle(kind,dims,0)
		check(car.get_meta("vehicle_mesh_revision",0)==14 and car.get_meta("authored_vehicle","")==kind and not car.render_parts.is_empty(),"complete authored vehicle "+kind)
		var bounds := AABB()
		var found: bool = false
		var triangles: int = 0
		for part in car.render_parts:
			var local: AABB = car.global_transform.affine_inverse()*part.global_transform*part.get_aabb()
			bounds = bounds.merge(local) if found else local
			found = true
			for i in range(part.mesh.get_surface_count()):
				var count: int = part.mesh.surface_get_array_index_len(i)
				triangles += (count if count>0 else part.mesh.surface_get_array_len(i))/3
		check(bounds.size.is_equal_approx(dims) and absf(bounds.position.y)<0.001,"grounded exact vehicle envelope "+kind)
		check(triangles>1000 and triangles<25000,"bounded actual authored geometry "+kind)
		car.set_detail(2)
		for part in car.render_parts: check(part.visible,"complete vehicle visible at far LOD "+kind)
		car.free()
	for kind in ["barrel","dumpster","pole","sign"]:
		var mesh: ArrayMesh = UrbanDetail.model(kind)
		check(mesh!=null and mesh.get_surface_count()>=2,"detailed urban fixture "+kind)
	if OS.get_environment("REQUIRE_ARCHITECTURE_ASSETS")=="1":
		for kind in ["wood_planks","plaster_worn","brick","metal"]:
			var mat: StandardMaterial3D = Photo.architecture(kind,Color.WHITE)
			check(mat!=null and mat.albedo_texture!=null and mat.normal_enabled and mat.roughness_texture!=null,"photographic facade "+kind)
			check(mat==Photo.architecture(kind,Color.WHITE),"shared architecture material")
		for kind in ["pickup","sports","truck"]:
			var car = Roadside.new()
			root.add_child(car)
			car.make_vehicle(kind,Vector3(2,2,5),3,true)
			check(car.get_meta("vehicle_mesh_revision",0)==14 and not car.render_parts.is_empty(),"parked detailed vehicle "+kind)
			car.set_detail(2)
			for part in car.near_details: check(not part.visible,"wreck detail culled")
			car.free()
		for name in ["debris-bumper","debris-door","debris-tire"]: check(Roadside.alternate(name)!=null,"imported wreck piece "+name)
	var dressing = Dressing.new()
	root.add_child(dressing)
	var field = Height.new(194)
	var roads = Roads.new(194)
	var buildings: Array = [{"id":"yard_test","kind":"house","position":Vector2(46,46),"footprint":Vector2(5,6),"facing":Vector2.RIGHT}]
	var cell = Vector2i(1,1)
	dressing.setup(cell,194,field,roads,buildings,[],[])
	var prior: Array = dressing.records.duplicate(true)
	var marks: Array = dressing.marks.duplicate(true)
	dressing.describe(cell,194,field,roads,buildings,[],[])
	check(not prior.is_empty() and prior==dressing.records and not marks.is_empty() and marks==dressing.marks,"deterministic yard composition")
	for record in prior: check(Dressing.clear_point(record.position,cell,buildings,[],[]),"yard accents respect footprint and doorway")
	check(dressing.get_child_count()<=6 and prior.size()<=Dressing.MAX_ACCENTS,"bounded yard batches")
	dressing.set_detail(2,2)
	check(not dressing.visible,"far yard composition culled")
	dressing.free()
	var fx = FX.new()
	root.add_child(fx)
	fx.setup()
	check(fx.player_shadow.multimesh.instance_count==1 and fx.contacts.multimesh.instance_count==FX.MAX_CONTACTS,"independent bounded player contact")
	fx.burst(Vector3.ZERO,true,Vector3.RIGHT)
	check(not fx.particles.is_empty() and bool(fx.particles[0].hit),"directional hit feedback")
	for i in range(20): fx.burst(Vector3.ZERO,true)
	check(fx.particles.size()<=FX.MAX_PARTICLES,"impact particle budget")
	fx.step(1.0)
	check(fx.particles.is_empty() and fx.impacts.multimesh.visible_instance_count==0,"impact expiry")
	fx.freeze()
	check(fx.contacts.multimesh.visible_instance_count==0 and fx.player_shadow.multimesh.visible_instance_count==0,"clear contact pools on suspension")
	fx.free()
	check(Conditions.sun_rotation(8.0)!=Conditions.sun_rotation(12.0) and Conditions.sun_rotation(12.0).x<Conditions.sun_rotation(8.0).x,"continuous directional daylight")
	check(Conditions.wetness(0)==0.0 and Conditions.wetness(3)==1.0,"weather material response")
	check(Conditions.fog_density(12.0,3)>Conditions.fog_density(12.0,0),"weather atmosphere")
	print("Open world graphics: %d failures" % failures)
	quit(0 if failures==0 else 1)
