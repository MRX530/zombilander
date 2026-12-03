extends SceneTree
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
	var canopy: ArrayMesh = Illustrated.crown(712)
	var colors: PackedColorArray = canopy.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	check(canopy.get_surface_count()==1 and colors.size()>100 and canopy.get_aabb().size.y>0.8,"sculpted colored canopy mesh")
	check(canopy.surface_get_arrays(0)==Illustrated.crown(712).surface_get_arrays(0),"deterministic shared foliage")
	var palm: ArrayMesh = Palm.build()
	check(palm.get_surface_count()==1 and palm.get_aabb().size.x>0.8,"shared tropical foliage geometry")
	for path in ["wildlife/shepherd","apocalypse/roadside_barrel","apocalypse/roadside_lamp","apocalypse/roadside_barrier"]:
		var scene = load("res://assets/models/"+path+".gltf") as PackedScene
		check(scene!=null,"imported "+path)
	var truck = Roadside.new()
	root.add_child(truck)
	truck.make_vehicle("truck",Vector3(2,2.8,6),0)
	var painted: bool = false
	for part in truck.render_parts:
		for i in range(part.mesh.get_surface_count()):
			var material = part.get_active_material(i)
			if material is ShaderMaterial:
				painted = painted or material.get_shader_parameter("base_atlas") is Texture2D
	check(painted,"weathered vehicle uses original atlas")
	truck.free()
	if OS.get_environment("REQUIRE_ARCHITECTURE_ASSETS")=="1":
		for kind in ["wood_planks","plaster_worn","brick","metal"]:
			var mat: StandardMaterial3D = Photo.architecture(kind,Color.WHITE)
			check(mat!=null and mat.albedo_texture!=null and mat.normal_enabled and mat.roughness_texture!=null,"photographic facade "+kind)
			check(mat==Photo.architecture(kind,Color.WHITE),"shared architecture material")
		for kind in ["pickup","sports","truck"]:
			var car = Roadside.new()
			root.add_child(car)
			car.make_vehicle(kind,Vector3(2,2,5),3,true)
			check(car.has_meta("alternate_vehicle") and not car.render_parts.is_empty(),"parked alternate "+kind)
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
