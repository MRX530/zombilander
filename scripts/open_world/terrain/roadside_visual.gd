extends Node3D
const Scene14 = preload("res://scripts/open_world/terrain/scene14_assets.gd")
const Realistic = preload("res://scripts/open_world/terrain/realistic_assets.gd")
const VehicleMesh = preload("res://scripts/open_world/terrain/vehicle_mesh.gd")
const UrbanDetail = preload("res://scripts/open_world/terrain/urban_detail.gd")
const Grid = preload("res://scripts/open_world/core/chunk_coordinates.gd")
const Building = preload("res://scripts/open_world/terrain/building_visual.gd")
const Surfaces = preload("res://scripts/open_world/terrain/surface_library.gd")
const Scenery = preload("res://scripts/open_world/terrain/scenery_assets.gd")
const VEHICLES = {
	"pickup":preload("res://assets/models/apocalypse/pickup.gltf"),
	"sports":preload("res://assets/models/apocalypse/sports.gltf"),
	"truck":preload("res://assets/models/apocalypse/truck.gltf")
}
const ALTERNATES = {"pickup":"truck","sports":"sedan","truck":"delivery"}
const CAR_ROOT = "res://assets/models/vehicles_cc0/"
static var alternate_scenes: Dictionary = {}
const FIXTURES = {"barrel":preload("res://assets/models/apocalypse/roadside_barrel.gltf"),"pole":preload("res://assets/models/apocalypse/roadside_lamp.gltf"),"fence":preload("res://assets/models/apocalypse/roadside_barrier.gltf")}
static var unit_box: BoxMesh
static var unit_cylinder: CylinderMesh
static var muted_materials: Dictionary = {}
var near_details: Array[MeshInstance3D] = []
var realistic_visual: Node3D
var replacement_parts: Array[MeshInstance3D] = []
var render_parts: Array[MeshInstance3D] = []

func block(center: Vector3,size: Vector3,tint: Color,detail: bool = false) -> MeshInstance3D:
	if unit_box==null: unit_box = BoxMesh.new()
	var mesh = MeshInstance3D.new()
	mesh.mesh = unit_box
	mesh.position = center
	mesh.scale = size
	mesh.material_override = Building.material_for(tint)
	add_child(mesh)
	render_parts.append(mesh)
	if detail: near_details.append(mesh)
	return mesh

func setup(cell: Vector2i,data: Dictionary) -> void:
	var local: Vector2 = data.position-Vector2(cell)*Grid.CHUNK_SIZE
	position = Vector3(local.x,float(data.ground),local.y)
	rotation.y = data.yaw
	set_meta("roadside_prop",true)
	var kind: String = data.kind
	var dimensions: Vector3 = data.size
	var fence: MeshInstance3D = Scenery.fit("fence",dimensions) if kind=="fence" else null
	if fence!=null:
		add_child(fence)
		render_parts.append(fence)
		if posmod(hash([cell,data.position]),3)!=0:
			realistic_visual = Scene14.fit("concrete_road_barrier_02",dimensions)
			if realistic_visual!=null:
				add_child(realistic_visual)
				replacement_parts.append(fence)
				set_detail(0)
	elif kind=="pole" and cell in [Vector2i(-1,0),Vector2i(0,0)]:
		make_utility_pole(dimensions)
	elif VEHICLES.has(kind):
		make_vehicle(kind,dimensions,posmod(hash([cell,data.position]),4),true)
	else:
		make_fixture(kind,dimensions)
	if kind in ["dumpster","barrel","pickup","sports","truck"]:
		# Low clutter outside existing prop bounds, not additional collision.
		var accent: MeshInstance3D
		if VEHICLES.has(kind):
			accent = Scene14.fit("old_tyre",Vector3(0.60,0.60,0.20))
		if accent==null: accent = Scenery.fit("tires" if VEHICLES.has(kind) else "trash",Vector3(0.40,0.30,0.40))
		if accent!=null:
			accent.position = Vector3(dimensions.x*0.5+0.22,0.0,dimensions.z*0.20)
			if accent.has_meta("scene14_asset"):
				accent.rotation.x = PI*0.5
				accent.position += Vector3(0,0.10,-0.30)
			add_child(accent)
			render_parts.append(accent)
			near_details.append(accent)
	if data.solid:
		var body = StaticBody3D.new()
		body.set_meta("kind","Roadside_"+kind)
		var collision = CollisionShape3D.new()
		var shape = BoxShape3D.new()
		shape.size = dimensions
		collision.shape = shape
		collision.position.y = dimensions.y*0.5
		body.add_child(collision)
		add_child(body)

static func alternate(model_name: String) -> PackedScene:
	if alternate_scenes.has(model_name): return alternate_scenes[model_name] as PackedScene
	var path: String = CAR_ROOT+model_name+".glb"
	if not ResourceLoader.exists(path): return null
	var packed = load(path) as PackedScene
	if packed!=null: alternate_scenes[model_name] = packed
	return packed

func make_vehicle(kind: String,size: Vector3,variant: int = 0,parked: bool = false) -> void:
	var packed: PackedScene = VEHICLES.get(kind,FIXTURES.get(kind))
	# Parked variants use distinct authored silhouettes, not rescaled copies.
	# Keep the moving pickup unchanged to preserve its heading and collider.
	var alternate_name: String = ""
	if parked and VEHICLES.has(kind) and variant%2==1:
		var candidate: PackedScene = alternate(ALTERNATES[kind])
		if candidate!=null:
			packed = candidate
			alternate_name = ALTERNATES[kind]
	# Use complete authored vehicle geometry instead of the open procedural shell.
	# The original collision envelope and transport state are unchanged.
	if packed==null:
		block(Vector3(0,size.y*0.5,0),size,Color("#777b72"))
		return
	var model = Node3D.new()
	var source = packed.instantiate() as Node3D
	model.add_child(source)
	add_child(model)
	var bounds = AABB()
	var found: bool = false
	for item in model.find_children("*","MeshInstance3D",true,false):
		var part = item as MeshInstance3D
		if part.mesh==null: continue
		var local_bounds: AABB = global_transform.affine_inverse()*part.global_transform*part.get_aabb()
		bounds = bounds.merge(local_bounds) if found else local_bounds
		found = true
		render_parts.append(part)
	if not found or minf(bounds.size.x,minf(bounds.size.y,bounds.size.z))<0.01:
		remove_child(model)
		model.free()
		render_parts.clear()
		block(Vector3(0,size.y*0.5,0),size,Color("#777b72"))
		return
	# Normalize the authored vehicle length axis before fitting the collider.
	if VEHICLES.has(kind) and bounds.size.x>bounds.size.z:
		source.rotation.y += PI*0.5
		found = false
		for part in render_parts:
			var adjusted: AABB = global_transform.affine_inverse()*part.global_transform*part.get_aabb()
			bounds = bounds.merge(adjusted) if found else adjusted
			found = true
	var factor: Vector3 = size/bounds.size
	if kind=="pole": factor = Vector3.ONE*(size.y/bounds.size.y)
	model.scale *= factor
	model.position = -Vector3(bounds.get_center().x,bounds.position.y,bounds.get_center().z)*factor
	for part in render_parts:
		for i in range(part.mesh.get_surface_count()):
			var original = part.get_active_material(i)
			if original is StandardMaterial3D:
				var tone: Color = [Color("#c9c5b9"),Color("#b4c1b6"),Color("#c3b5a6"),Color("#aab5bf")][variant]
				var painted: bool = VEHICLES.has(kind) and original.albedo_texture!=null and original.transparency==BaseMaterial3D.TRANSPARENCY_DISABLED
				var is_wheel: bool = "wheel" in String(part.name).to_lower()
				var key: Array = [original,variant,painted,parked,is_wheel]
				if painted:
					if not muted_materials.has(key):
						var illustrated = ShaderMaterial.new()
						illustrated.shader = preload("res://shaders/open_world_vehicle_painted.gdshader")
						illustrated.set_shader_parameter("base_atlas",original.albedo_texture)
						illustrated.set_shader_parameter("wear_map",Surfaces.tile("soil"))
						illustrated.set_shader_parameter("paint_tone",original.albedo_color*tone)
						illustrated.set_shader_parameter("wear_phase",float(variant)*0.173)
						illustrated.set_shader_parameter("abandonment",0.80 if parked else 0.0)
						illustrated.set_shader_parameter("wheel_surface",is_wheel)
						muted_materials[key] = illustrated
					part.set_surface_override_material(i,muted_materials[key])
					continue
				if not muted_materials.has(key):
					var material = original.duplicate() as StandardMaterial3D
					material.albedo_color *= tone
					material.roughness = maxf(material.roughness,0.74)
					muted_materials[key] = material
				part.set_surface_override_material(i,muted_materials[key])
	if VEHICLES.has(kind):
		set_meta("vehicle_mesh_revision",16)
		set_meta("vehicle_source",alternate_name if not alternate_name.is_empty() else "apocalypse/"+kind)
		set_meta("authored_vehicle",kind)
		if parked and kind=="sports" and variant==2:
			realistic_visual = Realistic.fit(self,"covered_car",size)
			if realistic_visual!=null:
				replacement_parts.assign(render_parts)
				set_meta("realistic_replacement","covered_car")
				set_detail(0)
		if parked and variant>=2 and realistic_visual==null: add_wreck_detail(size,variant)

## Detached parts stay at the edge of the existing parked car envelope.
## They are cosmetic and disappear with near LOD, no new collision bodies.
func add_wreck_detail(size: Vector3,variant: int) -> void:
	var debris_name: String = "debris-bumper" if variant==2 else "debris-door"
	var packed: PackedScene = alternate(debris_name)
	if packed==null: return
	var pivot = Node3D.new()
	pivot.position = Vector3(size.x*0.30,0.05,size.z*0.47)
	pivot.rotation.y = 0.5 if variant==2 else -0.6
	var piece = packed.instantiate() as Node3D
	pivot.add_child(piece)
	add_child(pivot)
	var found: bool = false
	var bounds = AABB()
	for item in piece.find_children("*","MeshInstance3D",true,false):
		var part = item as MeshInstance3D
		if part.mesh==null: continue
		var box: AABB = pivot.global_transform.affine_inverse()*part.global_transform*part.get_aabb()
		bounds = bounds.merge(box) if found else box
		found = true
		render_parts.append(part)
		near_details.append(part)
	if found:
		var factor: float = 0.75/maxf(0.01,maxf(bounds.size.x,maxf(bounds.size.y,bounds.size.z)))
		piece.scale *= factor
		piece.position = -Vector3(bounds.get_center().x,bounds.position.y,bounds.get_center().z)*factor
	else: pivot.queue_free()

func make_utility_pole(size: Vector3) -> void:
	var concrete:=Color("#87877c")
	var iron:=Color("#514f43")
	block(Vector3(0,size.y*0.5,0),Vector3(0.23,size.y,0.23),concrete)
	block(Vector3(0,size.y-0.48,0),Vector3(1.30,0.12,0.13),iron)
	for x in [-0.52,0.0,0.52]:
		block(Vector3(x,size.y-0.32,0),Vector3(0.10,0.22,0.10),Color("#aea68c"))
	block(Vector3(0.19,size.y-1.24,0),Vector3(0.19,0.36,0.22),iron)
	set_meta("urban_mesh_revision",13)
	set_meta("tropical_utility_pole",true)
	set_meta("tropical_pole_height",size.y)

func make_fixture(kind: String,size: Vector3) -> void:
	var detailed: MeshInstance3D = UrbanDetail.fit(kind,size)
	if detailed!=null:
		add_child(detailed)
		render_parts.append(detailed)
		set_meta("urban_mesh_revision",13)
		if kind=="pole":
			# Decorative lamp model; retain the original pole collider and base.
			realistic_visual = Realistic.fit(self,"street_lamp_01",Vector3(1.4,size.y,1.4),0.0,false,true)
			if realistic_visual!=null:
				replacement_parts.append(detailed)
				set_meta("realistic_replacement","street_lamp_01")
				set_detail(0)
		elif kind=="dumpster":
			var anchor := Node3D.new()
			add_child(anchor)
			realistic_visual = Realistic.fit(anchor,"metal_trash_can",size,0.0,false)
			if realistic_visual!=null:
				replacement_parts.append(detailed)
				set_meta("realistic_replacement","metal_trash_can")
				set_detail(0)
			else: anchor.free()
		return
	var metal = Color("#696b61")
	var rust = Color("#785c43")
	match kind:
		"pole":
			block(Vector3(0,2.7,0),Vector3(0.24,5.4,0.24),Color("#716b59"))
			block(Vector3(0,4.95,0),Vector3(1.5,0.14,0.15),metal)
			for x in [-0.60,0.60]:
				block(Vector3(x,5.10,0),Vector3(0.16,0.25,0.16),Color("#353c38"),true)
			block(Vector3(0.54,4.50,0),Vector3(1.0,0.13,0.14),metal,true)
			block(Vector3(1.0,4.43,0),Vector3(0.28,0.14,0.36),Color("#b2ae91"),true)
		"sign":
			block(Vector3(0,1.1,0),Vector3(0.10,2.2,0.10),metal)
			block(Vector3(0,1.95,0),Vector3(0.68,0.64,0.08),Color("#967a41"))
			block(Vector3(0,1.95,0.05),Vector3(0.40,0.09,0.025),Color("#35372e"),true)
		"fence":
			for x in [-1.05,1.05]:
				block(Vector3(x,0.62,0),Vector3(0.12,1.24,0.12),metal)
			for y in [0.28,1.05]:
				block(Vector3(0,y,0),Vector3(2.4,0.10,0.11),rust)
			for i in range(9):
				block(Vector3(-1.0+i*0.25,0.65,0),Vector3(0.045,1.0,0.05),metal,true)
		"dumpster":
			block(Vector3(0,0.52,0),Vector3(1.65,0.96,0.95),Color("#4b6151"))
			block(Vector3(0,1.06,0),Vector3(1.68,0.14,0.98),Color("#303c33"))
			for x in [-0.62,0.62]:
				block(Vector3(x,0.10,0),Vector3(0.22,0.20,0.45),Color("#292c29"))
				block(Vector3(x,0.56,0.48),Vector3(0.08,0.75,0.08),rust,true)
		"barrel":
			if unit_cylinder==null:
				unit_cylinder = CylinderMesh.new()
				unit_cylinder.top_radius = 0.5
				unit_cylinder.bottom_radius = 0.5
				unit_cylinder.height = 1.0
				unit_cylinder.radial_segments = 12
			var barrel = MeshInstance3D.new()
			barrel.mesh = unit_cylinder
			barrel.scale = size
			barrel.position.y = size.y*0.5
			barrel.material_override = Building.material_for(rust)
			add_child(barrel)
			render_parts.append(barrel)

func set_detail(tier: int) -> void:
	for detail in near_details: detail.visible = tier==0
	if is_instance_valid(realistic_visual):
		realistic_visual.visible = tier==0
		for part in replacement_parts: part.visible = tier!=0 and not near_details.has(part)
	for part in render_parts:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if tier>=2 or near_details.has(part) else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
