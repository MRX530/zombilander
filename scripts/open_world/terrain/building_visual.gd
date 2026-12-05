extends Node3D
## Stable exterior shells with reusable material and mesh resources.
const Detail = preload("res://scripts/open_world/terrain/architectural_detail.gd")
const Grid = preload("res://scripts/open_world/core/chunk_coordinates.gd")
const Surfaces = preload("res://scripts/open_world/terrain/surface_library.gd")
const Scenery = preload("res://scripts/open_world/terrain/scenery_assets.gd")
const Photo = preload("res://scripts/open_world/terrain/photographic_surfaces.gd")
const RegionalHouses = preload("res://scripts/open_world/terrain/regional_houses.gd")
const ExternalHouse = preload("res://scripts/open_world/terrain/external_house.gd")
const Foot=preload("res://scripts/open_world/terrain/foundation_footprint.gd")
static var materials: Dictionary = {}
static var walls: Dictionary = {}
static var unit_box: BoxMesh
static var roof_mesh: PrismMesh
static var tank_mesh: CylinderMesh
static var roof_materials: Dictionary = {}
static var wood_materials: Dictionary = {}
static var vine_material: StandardMaterial3D
static var weathered_roofs: Dictionary = {}
var details: Array[MeshInstance3D] = []
var detail_batches: Array[MultiMeshInstance3D] = []
var facade_batches: Array[MultiMeshInstance3D] = []
var architecture_detail: Node3D

func set_detail(enabled: bool) -> void:
	for item in details: item.visible = enabled
	for batch in detail_batches: batch.visible = enabled
	if is_instance_valid(architecture_detail): architecture_detail.visible = enabled

static func material_for(tint: Color) -> StandardMaterial3D:
	if not materials.has(tint):
		var value = StandardMaterial3D.new()
		value.albedo_color = tint
		value.roughness = 0.93
		materials[tint] = value
	return materials[tint]

static func wall_material(tint: Color) -> StandardMaterial3D:
	if not walls.has(tint):
		var mat = Photo.architecture("plaster_worn",tint.lightened(0.17),2.0)
		if mat==null:
			mat = Surfaces.material("plaster",tint)
			mat.uv1_scale = Vector3(2,2,1)
		walls[tint] = mat
	return walls[tint]

static func roof_material(tint: Color) -> StandardMaterial3D:
	if not roof_materials.has(tint):
		var mat = Surfaces.material("roof",tint)
		mat.uv1_scale = Vector3(1.5,1.5,1)
		roof_materials[tint] = mat
	return roof_materials[tint]

static func wood_material(tint: Color) -> StandardMaterial3D:
	if not wood_materials.has(tint):
		var mat = Photo.architecture("wood_planks",tint.lightened(0.25),2.0)
		wood_materials[tint] = mat if mat!=null else Surfaces.material("wood",tint)
	return wood_materials[tint]

## Keep the authored tiles and UVs, but mute their bright orange palette.
static func weather_roof(node: MeshInstance3D,style: int) -> void:
	for i in range(node.mesh.get_surface_count()):
		var original = node.mesh.surface_get_material(i)
		if not original is StandardMaterial3D: continue
		var key: Array = [original,style%3]
		if not weathered_roofs.has(key):
			var mat = original.duplicate() as StandardMaterial3D
			mat.albedo_color *= [Color("#a2a39b"),Color("#b0a28c"),Color("#87938d")][style%3]
			mat.roughness = 0.97
			mat.metallic_specular = 0.11
			weathered_roofs[key] = mat
		node.set_surface_override_material(i,weathered_roofs[key])

func block(center: Vector3,size: Vector3,tint: Color,detail: bool = false) -> MeshInstance3D:
	if unit_box==null: unit_box = BoxMesh.new()
	var node = MeshInstance3D.new()
	node.mesh = unit_box
	node.scale = size
	node.material_override = material_for(tint)
	node.position = center
	add_child(node)
	if detail: details.append(node)
	return node

func facade(front: Vector2,depth: float,offset: float,y: float,width: float,height: float,thickness: float,tint: Color,detail: bool = false) -> MeshInstance3D:
	var side = Vector2(-front.y,front.x)
	var p: Vector2 = front*depth+side*offset
	var dimensions = Vector3(thickness,height,width) if absf(front.x)>0.5 else Vector3(width,height,thickness)
	return block(Vector3(p.x,y,p.y),dimensions,tint,detail)

func window(front: Vector2,depth: float,offset: float,y: float,width: float,height: float,boarded: bool) -> void:
	var frame = facade(front,depth+0.045,offset,y,width+0.18,height+0.17,0.085,Color("#b4ad96"))
	frame.material_override = wood_material(Color("#9b8c73"))
	facade(front,depth+0.095,offset,y,width,height,0.035,Color("#202c2b"))
	# Thin reflection and perimeter inset are fixed geometry, not expensive glass.
	facade(front,depth+0.12,offset-width*0.23,y+height*0.20,width*0.35,0.025,0.018,Color("#87928a"),true)
	facade(front,depth+0.12,offset,y,0.055,height,0.035,Color("#777e72"),true)
	facade(front,depth+0.12,offset,y,width,0.055,0.035,Color("#777e72"),true)
	facade(front,depth+0.15,offset,y-height*0.5-0.08,width+0.25,0.11,0.16,Color("#89877b"),true)
	if boarded:
		for dy in [-0.20,0.20]:
			var plank = facade(front,depth+0.16,offset,y+dy,width+0.12,0.14,0.08,Color("#78684f"),true)
			plank.material_override = wood_material(Color("#8b755a"))

func setup(data: Dictionary) -> void:
	assert(get_child_count()==0)
	var p: Vector2 = data.position-Vector2(data.cell)*Grid.CHUNK_SIZE
	var floor_y: float = data.floor_y
	position = Vector3(p.x,floor_y,p.y)
	var size: Vector2 = data.footprint
	var h: float = data.height
	var foundation: float = floor_y-float(data.foundation_y)
	var variant: int = data.variant
	var style: int = posmod(hash(data.id),6)
	var tint: Color = [Color("#c4bda6"),Color("#b7ac86"),Color("#829f92"),Color("#c6ae8e"),Color("#b18e80"),Color("#9caab4")][style]
	var front: Vector2 = data.facing
	var depth: float = size.x*0.5 if absf(front.x)>0.5 else size.y*0.5
	var width: float = size.y if absf(front.x)>0.5 else size.x
	var support:Rect2=Foot.support_rect(data)
	var center:Vector2=support.get_center()
	var base_wall = block(Vector3(center.x,-foundation*0.5,center.y),Vector3(support.size.x,foundation,support.size.y),Color("#565a54"))
	base_wall.set_meta("wall_support",support)
	var brick = Photo.architecture("brick",Color("#827b70"),2.0)
	if brick!=null: base_wall.material_override = brick
	if data.has("external_asset") and ExternalHouse.attach(self,data):
		# Keep support geometry, but any exposed contact reads as compacted
		# earth/aged stone, not a conspicuous brick podium.
		base_wall.name="ExternalFoundation"
		# Full GLB envelope is still used for legacy gameplay collisions,
		# not for visible support. For an open forecourt only the kiosk
		# needs support; the authored pavement stays a separate surface.
		set_meta("foundation_support",support)
		var earth:StandardMaterial3D=Photo.architecture("ground",Color("#80776a"),2.0)
		base_wall.material_override=earth if earth!=null else Surfaces.material("soil",Color("#817760"))
		return
	# Missing source fallback must support its procedural wall footprint.
	if data.has("external_asset"):
		base_wall.position.x=0.0
		base_wall.position.z=0.0
		base_wall.scale.x=maxf(0.01,size.x-2.0*Foot.INSET)
		base_wall.scale.z=maxf(0.01,size.y-2.0*Foot.INSET)
	if data.kind=="house":
		RegionalHouses.build(self,data)
		add_yard_story(size,front,style)
		batch_facade()
		return
	var shell = block(Vector3(0,h*0.5,0),Vector3(size.x,h,size.y),tint)
	shell.material_override = wood_material(tint.darkened(0.06)) if data.kind=="house" and style%2==1 else wall_material(tint)
	# Gables and flat concrete roofs remain within the original solid footprint.
	if data.kind=="house" and style%3!=0:
		var authored_roof = Scenery.fit("roof",Vector3(size.x+0.30,1.35,size.y+0.30))
		if authored_roof!=null:
			authored_roof.position.y = h-0.04
			weather_roof(authored_roof,style)
			add_child(authored_roof)
		else:
			# Do not bake or allocate a procedural roof that will be discarded.
			if roof_mesh==null: roof_mesh = PrismMesh.new()
			var roof = MeshInstance3D.new()
			roof.mesh = roof_mesh
			roof.scale = Vector3(size.x+0.25,0.95,size.y+0.25)
			roof.position = Vector3(0,h+0.475,0)
			roof.material_override = roof_material(Color("#86594a") if style%2==0 else Color("#606a64"))
			add_child(roof)
		# Fascia and chimney add a readable roof silhouette without changing
		# the original footprint or entrance. No additional physics bodies.
		for sign_value in [-1.0,1.0]:
			block(Vector3(sign_value*(size.x*0.5+0.07),h+0.04,0),Vector3(0.15,0.18,size.y+0.30),Color("#4c483e"),true)
		var chimney = block(Vector3(size.x*0.18,h+0.95,-size.y*0.22),Vector3(0.43,1.15,0.45),Color("#786d60"),true)
		chimney.material_override = wall_material(Color("#8a7d6e"))
		block(Vector3(size.x*0.18,h+1.55,-size.y*0.22),Vector3(0.57,0.12,0.57),Color("#4a4741"),true)
	else:
		var flat_roof = block(Vector3(0,h+0.10,0),Vector3(size.x+0.22,0.20,size.y+0.22),Color("#777b72"))
		flat_roof.material_override = wall_material(Color("#777b72"))
		for sign_value in [-1.0,1.0]:
			block(Vector3(sign_value*(size.x*0.5-0.08),h+0.30,0),Vector3(0.14,0.40,size.y),Color("#8e9186"))
			block(Vector3(0,h+0.30,sign_value*(size.y*0.5-0.08)),Vector3(size.x,0.40,0.14),Color("#8e9186"))
		if style%2==0:
			block(Vector3(-size.x*0.23,h+0.45,-size.y*0.22),Vector3(0.8,0.7,0.8),Color("#464c47"),true)
	var door_width: float = 2.15 if data.kind=="warehouse" else 1.05
	var door_height: float = 2.35 if data.kind=="warehouse" else 2.0
	facade(front,depth+0.035,0,door_height*0.5,door_width+0.20,door_height+0.10,0.08,Color("#bab49e"))
	var door = facade(front,depth+0.095,0,door_height*0.5,door_width,door_height,0.055,Color("#464c45"))
	if data.kind=="house":
		door.material_override = wood_material(Color("#756451"))
		# Recessed dark outline, horizontal bracing and a low threshold.
		for y in [0.35,1.68]:
			var brace = facade(front,depth+0.135,0,y,door_width*0.88,0.095,0.036,Color("#675644"),true)
			brace.material_override = wood_material(Color("#776653"))
		facade(front,depth+0.16,0,0.045,door_width+0.28,0.09,0.26,Color("#77746a"),true)
	elif data.kind=="warehouse":
		var metal = Photo.architecture("metal",Color("#94988e"),1.6)
		if metal!=null: door.material_override = metal
	facade(front,depth+0.145,door_width*0.33,1.0,0.07,0.08,0.06,Color("#b4ac85"),true)
	if data.kind=="warehouse":
		for y in range(1,8):
			facade(front,depth+0.13,0,y*0.28,door_width,0.035,0.025,Color("#777d73"),true)
		facade(front,depth+0.20,0,h-0.45,width*0.82,0.48,0.10,Color("#535b58"))
	elif data.kind=="shop":
		for sign_value in [-1.0,1.0]:
			window(front,depth,sign_value*width*0.27,1.42,width*0.25,1.36,variant==1)
		facade(front,depth+0.22,0,h-0.33,width*0.90,0.50,0.18,Color("#70654a"))
		facade(front,depth+0.40,0,h-0.76,width*0.90,0.10,0.65,Color("#525a4e"))
	else:
		for sign_value in [-1.0,1.0]:
			window(front,depth,sign_value*width*0.29,1.52,0.86,0.90,style%2==0)
		facade(front,depth+0.16,0,h-0.25,width*0.98,0.12,0.16,Color("#b8b19a"))
	# Side and rear elevations are visible from an isometric camera.
	for other in [Vector2(-front.y,front.x),Vector2(front.y,-front.x),-front]:
		var d: float = size.x*0.5 if absf(other.x)>0.5 else size.y*0.5
		window(other,d,0,1.55,0.88 if data.kind=="house" else 1.20,0.85,style%3==1)
	# Low wall trim and weathering remain visible at medium/far LOD.
	for other in [Vector2.RIGHT,Vector2.LEFT,Vector2.UP,Vector2.DOWN]:
		var d: float = size.x*0.5 if absf(other.x)>0.5 else size.y*0.5
		var w: float = size.y if absf(other.x)>0.5 else size.x
		facade(other,d+0.02,0,0.13,w,0.26,0.045,Color("#62675a"))
		# Narrow corner posts and lower damp strip break the flat wall silhouette.
		if data.kind=="house":
			for sign_value in [-1.0,1.0]:
				facade(other,d+0.032,sign_value*(w*0.5-0.09),h*0.5,0.13,h,0.07,tint.darkened(0.35),true)

	# Caribbean architecture: painted bands, iron grilles, awnings, water tanks.
	for other in [Vector2.RIGHT,Vector2.LEFT,Vector2.UP,Vector2.DOWN]:
		var d: float = size.x*0.5 if absf(other.x)>0.5 else size.y*0.5
		var w: float = size.y if absf(other.x)>0.5 else size.x
		facade(other,d+0.025,0,0.52,w,0.40,0.022,tint.darkened(0.28))
	if data.kind=="house":
		facade(front,depth+0.32,0,2.30,minf(width*0.82,3.4),0.10,0.64,Color("#777e78"),true)
		for sign_value in [-1.0,1.0]:
			for bar in [-0.24,0.0,0.24]:
				facade(front,depth+0.16,sign_value*width*0.29+bar,1.52,0.035,0.90,0.04,Color("#555c58"),true)
	if data.kind!="house" or style%3==0:
		if tank_mesh==null:
			tank_mesh = CylinderMesh.new()
			tank_mesh.top_radius = 0.5
			tank_mesh.bottom_radius = 0.5
			tank_mesh.height = 1.0
			tank_mesh.radial_segments = 10
		var tank = MeshInstance3D.new()
		tank.mesh = tank_mesh
		tank.scale = Vector3(0.95,0.85,0.95)
		tank.position = Vector3(size.x*0.23,h+0.70,size.y*0.18)
		tank.material_override = material_for(Color("#343d3b"))
		add_child(tank)
		details.append(tank)
		block(Vector3(size.x*0.23,h+0.25,size.y*0.18),Vector3(1.10,0.20,1.10),Color("#6e746d"),true)
	if data.kind=="house":
		if not add_authored_vines(size,h,front): add_vines(size,h,front,style)
		add_yard_story(size,front,style)
	batch_facade()
	architecture_detail = Detail.new()
	add_child(architecture_detail)
	architecture_detail.setup(data,false)

func add_authored_vines(size: Vector2,h: float,front: Vector2) -> bool:
	if Scenery.mesh_for("vine")==null: return false
	for face in [Vector2(-front.y,front.x),Vector2(front.y,-front.x)]:
		var depth: float = size.x*0.5 if absf(face.x)>0.5 else size.y*0.5
		var width: float = size.y if absf(face.x)>0.5 else size.x
		var side = Vector2(-face.y,face.x)
		var vine = Scenery.fit("vine",Vector3(0.90,minf(h-0.15,2.45),0.16))
		vine.rotation.y = atan2(face.x,face.y)
		var p: Vector2 = face*(depth+0.07)+side*(width*0.5-0.53)
		vine.position = Vector3(p.x,0.12,p.y)
		add_child(vine)
		details.append(vine)
	return true

## Small scene dressing beside the house, outside the doorway. These are
## visual-only, never interactable loot or new collision blockers.
func add_yard_story(size: Vector2,front: Vector2,style: int) -> void:
	var side = Vector2(-front.y,front.x)
	var depth: float = size.x*0.5 if absf(front.x)>0.5 else size.y*0.5
	var width: float = size.y if absf(front.x)>0.5 else size.x
	var sign_value: float = -1.0 if style%2==0 else 1.0
	var props = [["crate",Vector3(0.58,0.58,0.58),0.36],["pallet",Vector3(0.80,0.14,0.66),0.95],["trash",Vector3(0.36,0.36,0.36),1.45],["cinder",Vector3(0.34,0.18,0.19),1.85]]
	for i in range(props.size()):
		var entry: Array = props[i]
		var node = Scenery.fit(entry[0],entry[1])
		if node==null: continue
		var p: Vector2 = front*(depth+0.32+float(i%2)*0.20)+side*sign_value*(width*0.5-0.36-float(entry[2])*0.35)
		if absf(p.dot(side))<0.95:
			node.free()
			continue
		node.position = Vector3(p.x,0.01,p.y)
		node.rotation.y = atan2(front.x,front.y)+float(i)*0.37
		add_child(node)
		details.append(node)

## Leaf geometry hugs only the two side facades near their corners. Keep doors,
## windows and walkable approach clear; one detail mesh per house.
func add_vines(size: Vector2,h: float,front: Vector2,style: int) -> void:
	if vine_material==null:
		vine_material = StandardMaterial3D.new()
		vine_material.vertex_color_use_as_albedo = true
		vine_material.cull_mode = BaseMaterial3D.CULL_DISABLED
		vine_material.roughness = 1.0
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng = RandomNumberGenerator.new()
	rng.seed = hash([position,style,741])
	for face in [Vector2(-front.y,front.x),Vector2(front.y,-front.x)]:
		var depth: float = size.x*0.5 if absf(face.x)>0.5 else size.y*0.5
		var width: float = size.y if absf(face.x)>0.5 else size.x
		var side = Vector3(-face.y,0,face.x)
		var normal = Vector3(face.x,0,face.y)
		for trail in range(3):
			var sign_value: float = -1.0 if trail%2==0 else 1.0
			var offset: float = sign_value*maxf(0.65,width*0.5-0.40-0.13*trail)
			for step in range(18):
				var y: float = 0.25+float(step)*minf(0.12,(h-0.35)/18.0)
				var center: Vector3 = normal*(depth+0.075)+side*(offset+sin(float(step)*0.47+trail)*0.14)+Vector3.UP*y
				var radius: float = rng.randf_range(0.09,0.16)
				var tint: Color = [Color("#34482d"),Color("#536a36"),Color("#758449")][rng.randi_range(0,2)]
				var a: Vector3 = center-side*radius
				var b: Vector3 = center+Vector3.UP*radius
				var c: Vector3 = center+side*radius
				var d: Vector3 = center-Vector3.UP*radius
				for vertex in [a,b,c,a,c,d]:
					st.set_color(tint)
					st.add_vertex(vertex)
	st.generate_normals()
	var vines = MeshInstance3D.new()
	vines.name = "WallCreepers"
	vines.mesh = st.commit()
	vines.material_override = vine_material
	vines.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(vines)
	details.append(vines)

func batch_facade() -> void:
	# Preserve shell, foundation and roof; group smaller repeated boxes.
	var groups: Dictionary = {}
	for child in get_children():
		var node = child as MeshInstance3D
		if node==null or node.mesh!=unit_box or node==get_child(0) or node==get_child(1): continue
		var key: Array = [node.material_override,details.has(node)]
		if not groups.has(key): groups[key] = []
		groups[key].append(node)
	for key in groups:
		var nodes: Array = groups[key]
		if nodes.size()<2: continue
		var mm = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = unit_box
		mm.instance_count = nodes.size()
		for i in range(nodes.size()): mm.set_instance_transform(i,nodes[i].transform)
		var batch = MultiMeshInstance3D.new()
		batch.multimesh = mm
		batch.material_override = key[0]
		batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(batch)
		if key[1]: detail_batches.append(batch)
		else: facade_batches.append(batch)
		for node in nodes:
			details.erase(node)
			remove_child(node)
			node.free()
	# Thin decoration should not be rendered a second time in the shadow pass.
	for node in details: node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
