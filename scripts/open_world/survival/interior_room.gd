extends Node3D
## The real entrance is represented by an operable leaf inside the cutaway.
const ENTRY := Vector3(0,0,3.45)
const Finish = preload("res://scripts/open_world/survival/interior_finish.gd")
const Furniture = preload("res://scripts/open_world/survival/interior_furniture.gd")
const Photo = preload("res://scripts/open_world/terrain/photographic_surfaces.gd")
const Variation = preload("res://scripts/open_world/survival/interior_variation.gd")
const Atmosphere = preload("res://scripts/open_world/survival/interior_atmosphere.gd")
var atmosphere: Atmosphere
const Damage = preload("res://scripts/open_world/survival/interior_damage.gd")
var damage = Damage.new()
var variation: Dictionary = {"plan":0,"palette":0,"decor":0}
var placing_plan: bool = false
var furniture_count: int = 0
var decor_count: int = 0
var authored_count: int = 0
var room_kind: String = ""
var room_width: float = 0.0
var room_depth: float = 8.0
var entrance_width: float = 1.4
var entrance_height: float = 1.64
var architecture: Dictionary = {}
var selected_slot: String = ""
var zones: Array[Dictionary] = []
var solid_footprints: Array[Rect2] = []
const INTERACTION_REACH: float = 1.25
static var flat_materials: Dictionary = {}
static var tiled_materials: Dictionary = {}
var containers: Array[Dictionary] = []
var door_mesh: MeshInstance3D
var door_shape: CollisionShape3D
var fixture_nodes: Dictionary = {}
var entrance_bar: MeshInstance3D
var reinforcement: Array[MeshInstance3D] = []
var entrance_state: String = "closed"
var shell_visuals: Array[Node3D] = []
var floor_id: int = 0
var stair_landing: Vector2 = Vector2.INF
var stair_sign: Label3D
const Levels = preload("res://scripts/open_world/survival/interior_levels.gd")

func setup(at: Vector3,kind: String,site: String = "",seed_value: int = 194,override_plan: int = -1) -> void:
	position = at
	room_kind = kind
	variation = Variation.describe(seed_value,site)
	if override_plan>=0: variation.plan = posmod(override_plan,Variation.PLAN_COUNT)
	var shop := kind=="shop"
	var house := kind=="house"
	var width := 7.0 if house else 9.0
	var floor_tint := Color("#876d54") if house else Color("#a69e83")
	var walls := Color("#b4ad98") if house else Color("#afbaa1")
	match kind:
		"pharmacy":
			floor_tint = Color("#a4b4ae")
			walls = Color("#bbc8b9")
		"hardware":
			floor_tint = Color("#71695a")
			walls = Color("#9c8965")
		"warehouse":
			width = 11.0
			floor_tint = Color("#777672")
			walls = Color("#8e8d83")
		"clinic":
			floor_tint = Color("#899d9a")
			walls = Color("#aec1b8")
	floor_tint = Variation.tint(floor_tint,variation.palette)
	walls = Variation.tint(walls,variation.palette)
	room_width = width
	var floor_mesh = box(Vector3(0,-0.15,0),Vector3(width,0.3,8),floor_tint,true)
	var floor_material = Photo.architecture("wood_planks" if house else "plaster_worn",floor_tint.lightened(0.18),2.5)
	if floor_material!=null: floor_mesh.material_override = floor_material
	var back_side = box(Vector3(-width*0.5,0.75,0),Vector3(0.18,1.5,8),walls,true)
	var wall_material = Photo.architecture("plaster_worn",walls.lightened(0.12),2.0)
	if wall_material!=null: back_side.material_override = wall_material
	box(Vector3(width*0.5,0.42,0),Vector3(0.18,0.84,8),walls,true)
	var back_wall = box(Vector3(0,0.75,-4),Vector3(width,1.5,0.18),walls,true)
	if wall_material!=null: back_wall.material_override = wall_material
	# Continuous skirting and wall caps reinforce the cutaway silhouette.
	for side in [-1.0,1.0]:
		box(Vector3(side*(width*0.5-0.11),0.08,0),Vector3(0.055,0.16,7.8),Color("#71695b"),false)
	box(Vector3(0,0.08,-3.87),Vector3(width-0.25,0.16,0.055),Color("#71695b"),false)
	var wing := (width-1.4)*0.5
	for side in [-1.0,1.0]:
		box(Vector3(side*(0.7+wing*0.5),0.42,4),Vector3(wing,0.84,0.18),walls,true)
		make_window("window_left" if side<0 else "window_right",Vector3(side*(width*0.5-1.05),0.86,-3.85))
	door_mesh = box(Vector3(0,0.82,3.92),Vector3(1.4,1.64,0.12),Color("#525746"),false)
	var threshold := StaticBody3D.new()
	threshold.position = door_mesh.position
	add_child(threshold)
	door_shape = collider(threshold,Vector3(1.4,1.64,0.12))
	entrance_bar = box(Vector3(0,0.90,3.82),Vector3(1.34,0.15,0.09),Color("#8e694b"),false)
	entrance_bar.hide()
	for i in range(3):
		var plank = box(Vector3(0,0.40+float(i)*0.34,3.78),Vector3(1.46,0.13,0.10),Color("#79583c"),false)
		plank.rotation.z = 0.08 if i%2==0 else -0.07
		plank.hide()
		reinforcement.append(plank)
	# Mirror interior partitions and furnishings, never the fixed entry or
	# camera-facing cutaway walls. Alternative arrangements stay inside zones.
	placing_plan = true
	if shop:
		furniture("desk",Vector3(-2.8,0.55,2.2 if variation.plan>=2 else 1.4),Vector3(2.2,1.1,0.65),Color("#846f55"),true)
		furniture("computerScreen",Vector3(-3.15,1.28,2.2 if variation.plan>=2 else 1.4),Vector3(0.42,0.36,0.20),Color("#555b54"),false)
		zone("Sala de ventas",Rect2(-4.4,-2.15,8.8,6.05),Color("#a59d83"))
		zone("Depósito",Rect2(-4.4,-3.9,8.8,1.75),Color("#877a66"))
		partition_x(-2.15,-4.41,0.65,walls)
		partition_x(-2.15,2.1,4.41,walls)
		doorway(Vector3(1.375,0,-2.15),1.45,"stockroom")
		furniture("bookcaseOpen",Vector3(3.7,0.62,2.2 if variation.plan>=2 else 1.0),Vector3(0.65,1.24,1.65),Color("#8a845e"),true,PI*0.5,"display_shelf")
		container("cooler","Nevera",Vector3(-3.65,0,-1.20),Vector3(1.0,1.5,0.75),Color("#a7c0b6"),["water","dirty_water","food"])
		container("shelves","Estantes",Vector3(-0.30,0,-0.55),Vector3(0.8,1.35,2.2),Color("#8a845e"),["cloth","herbs","antiseptic","seeds"])
		container("stockroom","Almacén",Vector3(3.4,0,-3.05),Vector3(1.4,0.96,1.0),Color("#625440"),["wood","scrap","fuel"])
	elif house:
		# Two enclosed rear rooms, independent doors and open living/dining area.
		zone("Cocina",Rect2(-3.4,-3.9,3.4,3.05),Color("#a99b80"))
		zone("Dormitorio",Rect2(0,-3.9,3.4,3.05),Color("#89725a"))
		zone("Sala",Rect2(0,-0.85,3.4,4.75),Color("#8a7258"))
		zone("Comedor",Rect2(-3.4,-0.85,3.4,4.75),Color("#967d62"))
		partition_z(0,-3.91,-0.85,walls)
		partition_x(-0.85,-3.41,-2.45,walls)
		partition_x(-0.85,-1.05,1.05,walls)
		partition_x(-0.85,2.45,3.41,walls)
		doorway(Vector3(-1.75,0,-0.85),1.40,"kitchen")
		doorway(Vector3(1.75,0,-0.85),1.40,"bedroom")
		furniture("bedSingle",Vector3(1.05,0.38,-2.8),Vector3(1.1,0.76,2.0),Color("#746d4d"),true)
		furniture("loungeSofa",Vector3(2.80,0.44,2.65 if variation.plan>=2 else 2.15),Vector3(0.84,0.88,1.65),Color("#776e5b"),true,PI*0.5)
		furniture("tableCoffee",Vector3(1.52,0.26,2.9 if variation.plan>=2 else 2.55),Vector3(0.62,0.52,0.90),Color("#857257"),true,0.0,"coffee_table")
		furniture("rugRectangle",Vector3(1.98,0.014,2.6 if variation.plan>=2 else 2.17),Vector3(1.65,0.022,2.18),Color("#645a48"),false)
		furniture("kitchenSink",Vector3(-3.0,0.46,-2.0),Vector3(0.65,0.92,1.12),Color("#80796c"),true,PI*0.5)
		furniture("kitchenStove",Vector3(-3.0,0.48,-3.14),Vector3(0.65,0.96,0.76),Color("#8a8880"),true,PI*0.5)
		container("pantry","Despensa",Vector3(-1.15,0,-3.45),Vector3(1.05,1.20,0.65),Color("#615544"),["food","water","dirty_water","seeds"])
		container("wardrobe","Armario",Vector3(2.95,0,-2.72),Vector3(0.72,1.42,1.25),Color("#654a38"),["wood","cloth","herbs"])
		container("cabinet","Gabinete",Vector3(-2.8,0,2.55),Vector3(0.9,0.9,0.68),Color("#837c6e"),["antiseptic","scrap","fuel"])
		furniture("table",Vector3(-2.65,0.38,0.4 if variation.plan>=2 else 0.8),Vector3(0.70,0.76,0.95),Color("#78654f"),true,0.0,"dining_table")
		furniture("chair",Vector3(-2.65,0.44,1.25 if variation.plan>=2 else 1.65),Vector3(0.44,0.88,0.44),Color("#75634e"),true,0.0,"chair")
		furniture("cabinetBedDrawer",Vector3(0.48,0.26,-1.7),Vector3(0.45,0.52,0.45),Color("#77624b"),true)
	else:
		match kind:
			"pharmacy": pharmacy(walls)
			"hardware": hardware()
			"clinic": clinic(walls)
			_: warehouse()
	placing_plan = false
	damage.seal(self)
	atmosphere = Atmosphere.new()
	add_child(atmosphere)
	atmosphere.setup(room_width,kind,site,seed_value,solid_footprints)

func setup_level(at: Vector3,kind: String,site: String,seed_value: int,level: int) -> void:
	floor_id = level
	if level==0:
		setup(at,kind,site,seed_value)
		install_stairs()
		return
	position = at
	room_kind = kind
	variation = Variation.describe(seed_value,site)
	room_width = 7.0 if kind=="house" else (11.0 if kind=="warehouse" else 9.0)
	var width: float = room_width
	var tint := Color("#726d60") if level==-1 else (Color("#8d8a7c") if level==2 else Color("#a89b83"))
	var slab = box(Vector3(0,-0.15,0),Vector3(width,0.30,8),tint,true)
	var mat = Photo.architecture("wood_planks" if level==1 and kind=="house" else "plaster_worn",tint.lightened(0.18),2.5)
	if mat!=null: slab.material_override = mat
	# The outer walls are sealed on all non-ground floors, including roof parapets.
	for side in [-1.0,1.0]:
		box(Vector3(side*width*0.5,0.48,0),Vector3(0.18,0.96,8.0),tint.darkened(0.12),true)
		box(Vector3(0,0.48,side*4.0),Vector3(width,0.96,0.18),tint.darkened(0.12),true)
	# Keep the original encounter/navigation API; this entrance is not a world exit.
	door_mesh = box(Vector3(0,0.48,3.92),Vector3(1.4,0.96,0.12),tint,false)
	var threshold := StaticBody3D.new()
	add_child(threshold)
	threshold.position = door_mesh.position
	door_shape = collider(threshold,Vector3(1.4,0.96,0.12))
	entrance_bar = box(Vector3(0,0.7,3.82),Vector3(1.3,0.12,0.08),tint,false)
	entrance_bar.hide()
	set_door("closed")
	if level==-1:
		zone("Depósito subterráneo",Rect2(-width*0.5+0.1,-3.9,width-0.2,7.8),tint)
		furniture("bookcaseOpen",Vector3(-width*0.5+0.75,0.75,-1.65),Vector3(0.72,1.5,2.1),Color("#676258"),true,PI*0.5)
		container("basement_stock","Reserva del sótano",Vector3(width*0.5-0.85,0,-2.6),Vector3(1.05,0.85,1.3),Color("#706047"),["wood","scrap","fuel","dirty_water"])
		furniture("cardboardBoxClosed",Vector3(-width*0.5+1.0,0.28,1.0),Vector3(0.62,0.56,0.62),Color("#88724e"),true,0.0,"basement_box")
		box(Vector3(0,0.66,-3.62),Vector3(1.65,1.32,0.36),Color("#575a54"),true)
	elif level==1:
		zone("Habitación superior",Rect2(-width*0.5+0.1,-3.9,width-0.2,4.4),tint)
		zone("Distribuidor",Rect2(-width*0.5+0.1,0.5,width-0.2,3.4),tint.darkened(0.08))
		partition_x(-0.55,-width*0.5+0.09,-0.75,tint)
		partition_x(-0.55,0.75,width*0.5-0.09,tint)
		doorway(Vector3(0,0,-0.55),1.50,"upper_door")
		make_window("window_left",Vector3(-width*0.5+1.05,0.86,-3.85))
		make_window("window_right",Vector3(width*0.5-1.05,0.86,-3.85))
		furniture("bedSingle",Vector3(-width*0.5+0.85,0.38,-2.7),Vector3(1.1,0.76,2.0),Color("#756c58"),true)
		container("upper_locker","Armario superior",Vector3(width*0.5-0.75,0,-2.55),Vector3(0.92,1.45,1.0),Color("#746a58"),["cloth","food","water","antiseptic"])
		furniture("chair",Vector3(width*0.5-1.15,0.44,1.15),Vector3(0.44,0.88,0.44),Color("#73634f"),true,0.0,"upper_chair")
	else:
		zone("Azotea",Rect2(-width*0.5+0.1,-3.9,width-0.2,7.8),tint)
		# Ventilation and water tank silhouettes, not extra renewable resources.
		box(Vector3(-width*0.5+1.05,0.62,-2.5),Vector3(1.45,1.24,1.25),Color("#5f6966"),true)
		box(Vector3(-width*0.5+1.05,1.28,-2.5),Vector3(1.57,0.08,1.37),Color("#7f8980"),false)
		for i in range(5):
			box(Vector3(-width*0.5+0.55+float(i)*0.24,0.70,-1.86),Vector3(0.12,0.63,0.05),Color("#353b37"),false)
		container("roof_cache","Caja de mantenimiento",Vector3(width*0.5-0.85,0,-2.65),Vector3(1.0,0.7,0.8),Color("#817c66"),["scrap","cloth","wood"])
	damage.seal(self)
	atmosphere = Atmosphere.new()
	add_child(atmosphere)
	atmosphere.setup(width,kind,site+":"+str(level),seed_value,solid_footprints)
	install_stairs()

func setup_architecture(at: Vector3,kind: String,site: String,seed_value: int,level: int,profile: Dictionary,stairs: bool) -> void:
	# Work in metres with unscaled collision shapes and a real human capsule.
	position = at
	room_kind = kind
	floor_id = level
	architecture = profile.duplicate()
	room_width = profile.width
	room_depth = profile.depth
	entrance_width = profile.door.x
	entrance_height = profile.door.y
	variation = Variation.describe(seed_value,site)
	var w: float = room_width*0.5
	var d: float = room_depth*0.5
	var tint: Color = Variation.tint(Color("#a89c83") if level>=0 else Color("#6e6a60"),variation.palette)
	var material = Photo.architecture("wood_planks" if kind=="house" and level in [0,1] else "plaster_worn",tint.lightened(0.15),2.5)
	var opening: Rect2 = profile.get("stair_opening",Rect2()) if level==1 else Rect2()
	var sections: Array[Rect2] = [Rect2(-w,-d,room_width,room_depth)]
	if opening.has_area():
		sections.assign([Rect2(-w,-d,opening.position.x+w,room_depth),Rect2(opening.end.x,-d,w-opening.end.x,room_depth),Rect2(opening.position.x,-d,opening.size.x,opening.position.y+d),Rect2(opening.position.x,opening.end.y,opening.size.x,d-opening.end.y)])
	for section in sections:
		if not section.has_area(): continue
		var center: Vector2 = section.get_center()
		var slab = box(Vector3(center.x,-0.15,center.y),Vector3(section.size.x,0.30,section.size.y),tint,true)
		if material!=null: slab.material_override = material
	# Wall volumes are inside the same exterior footprint; low front/side
	# sections are deliberate camera cutaways, not scaled-down actor geometry.
	var wall_tint: Color = Variation.tint(Color("#d0c9b6") if kind=="house" else Color("#c3c9bd"),variation.palette)
	if level==-1: wall_tint = Color("#888980")
	var wall_material = Photo.architecture("plaster_worn",wall_tint.lightened(0.20),1.6)
	var back = box(Vector3(0,0.75,-d+0.12),Vector3(room_width,1.50,0.24),wall_tint,true)
	shell_visuals.append(back)
	back.set_meta("continuous_wall_normal",Vector3.FORWARD)
	if wall_material!=null: back.material_override = wall_material
	box(Vector3(0,0.085,-d+0.26),Vector3(room_width-0.50,0.17,0.055),Color("#817b68"),false)
	for sign_value in [-1.0,1.0]:
		var side_wall = box(Vector3(sign_value*(w-0.12),0.60,0),Vector3(0.24,1.20,room_depth),wall_tint,true)
		shell_visuals.append(side_wall)
		side_wall.set_meta("continuous_wall_normal",Vector3(sign_value,0,0))
		if wall_material!=null: side_wall.material_override = wall_material
		# The canonical camera looks from +X: cut only the visual wall, retain
		# its full collision and navigation envelope and expose the furnishings.
		if sign_value>0 and level in [0,1]:
			var visible_wall := MeshInstance3D.new()
			var cut_mesh := BoxMesh.new()
			cut_mesh.size = Vector3(0.24,0.42,room_depth)
			visible_wall.mesh = cut_mesh
			visible_wall.position.y = -0.39
			visible_wall.material_override = side_wall.material_override
			side_wall.mesh = null
			side_wall.add_child(visible_wall)
			visible_wall.set_meta("scene17_side_cutaway",true)
		box(Vector3(sign_value*(w-0.26),0.085,0),Vector3(0.055,0.17,room_depth-0.50),Color("#817b68"),false)
		if level==0:
			var wing: float = (room_width-entrance_width)*0.5
			var front_wall = box(Vector3(sign_value*(entrance_width+wing)*0.5,0.35,d-0.12),Vector3(wing,0.70,0.24),tint,true)
			front_wall.set_meta("continuous_wall_normal",Vector3.BACK)
			shell_visuals.append(front_wall)
		else:
			if sign_value<0: box(Vector3(0,0.55,d-0.12),Vector3(room_width,1.10,0.24),tint,true)
	door_mesh = box(Vector3(0,entrance_height*0.5,d-0.12),Vector3(entrance_width,entrance_height,0.12),Color("#595b4c"),false)
	var threshold := StaticBody3D.new()
	add_child(threshold)
	threshold.position = door_mesh.position
	door_shape = collider(threshold,Vector3(entrance_width,entrance_height,0.12))
	entrance_bar = box(Vector3(0,0.90,d-0.23),Vector3(entrance_width-0.06,0.15,0.09),Color("#8e694b"),false)
	entrance_bar.hide()
	for i in range(3):
		var plank = box(Vector3(0,0.40+float(i)*0.34,d-0.25),Vector3(entrance_width+0.06,0.13,0.10),Color("#79583c"),false)
		plank.rotation.z = 0.08 if i%2==0 else -0.07
		plank.hide()
		reinforcement.append(plank)
	set_door("closed")
	if level!=0: door_mesh.hide()
	# Match the main front facade window pair (offsets and opening sizes).
	if (level==0 and profile.paired) or (level==1 and profile.upper_windows):
		for sign_value in [-1.0,1.0]:
			architectural_window("window_left" if sign_value<0 else "window_right",Vector3(sign_value*float(profile.window_offset),float(profile.window_y) if level==0 else 1.35,d-0.25),Vector2(profile.window_width,profile.window_height))
	var left: float = -w+0.24
	var span: float = room_width-0.48
	var rear: float = -d+0.24
	var length: float = room_depth-0.48
	if level==0:
		zone("Sala y comedor" if kind=="house" else "Entrada y circulación",Rect2(left,0,span,d-0.24),tint.lightened(0.10))
		if kind=="house":
			zone("Cocina",Rect2(left,rear,-left,d-0.24),Color("#b7b8a5"))
			zone("Dormitorio",Rect2(0,rear,w-0.24,d-0.24),tint.lightened(0.12))
		else: zone("Almacenamiento",Rect2(left,rear,span,d-0.24),tint.darkened(0.05))
		if kind=="house":
			partition_z(0,rear,0.0,wall_tint)
			for side in [-1.0,1.0]:
				var center: float = side*w*0.44
				var door_w: float = 1.35
				var lo: float = left if side<0 else 0.0
				var hi: float = 0.0 if side<0 else w-0.24
				partition_x(0,lo,center-door_w*0.5,wall_tint)
				partition_x(0,center+door_w*0.5,hi,wall_tint)
				doorway(Vector3(center,0,0),door_w,"kitchen" if side<0 else "bedroom")
			container("pantry","Despensa",Vector3(left+0.42,0,rear+0.55),Vector3(0.72,1.2,0.8),Color("#615544"),["food","water","dirty_water","seeds"])
			container("wardrobe","Armario",Vector3(0.53,0,rear+0.48),Vector3(0.70,1.42,0.68),Color("#654a38"),["wood","cloth","herbs"])
			container("cabinet","Gabinete",Vector3(left+0.43,0,0.85),Vector3(0.72,0.9,0.65),Color("#837c6e"),["antiseptic","scrap","fuel"])
			furniture("bedSingle",Vector3(w-0.78,0.38,rear+1.02),Vector3(0.90,0.76,1.80),Color("#746d4d"),true)
			furniture("kitchenSink",Vector3(left+0.4,0.46,-0.92),Vector3(0.62,0.92,0.70),Color("#80796c"),true)
			furniture("tableCoffee",Vector3(w-0.90,0.26,0.85),Vector3(0.60,0.52,0.70),Color("#857257"),true,0.0,"coffee_table")
			var dining = furniture("table",Vector3(left+0.58,0.38,minf(d-0.90,1.90)),Vector3(0.62,0.76,0.65),Color("#78654f"),true,0.0,"dining_table")
			add_surface_detail(dining,"books",Vector3(0.07,0.43,0.04),Vector3(0.23,0.09,0.18))
			if room_depth>=6.0 and room_width>=6.0: furniture("chair",Vector3(left+1.28,0.44,minf(d-0.85,2.1)),Vector3(0.44,0.88,0.44),Color("#75634e"),true,0.0,"chair")
		else:
			var fixture_id: String = {"shop":"stockroom","pharmacy":"dispensary","hardware":"materials","clinic":"consultation"}.get(kind,"")
			if not fixture_id.is_empty():
				partition_x(0,left,-0.80,wall_tint)
				partition_x(0,0.80,w-0.24,wall_tint)
				doorway(Vector3(0,0,0),1.60,fixture_id)
			var specs: Array = {
				"shop":[["cooler","Nevera",["water","dirty_water","food"]],["shelves","Estantes",["cloth","herbs","antiseptic","seeds"]],["stockroom","Almacén",["wood","scrap","fuel"]]],
				"pharmacy":[["counter","Vitrina",["food","cloth","seeds"]],["medicine","Medicamentos",["antiseptic","herbs"]],["cold_storage","Nevera",["water","dirty_water","wood","scrap","fuel"]]],
				"hardware":[["fasteners","Herramientas",["scrap","cloth"]],["materials","Materiales",["wood","seeds"]],["chemicals","Suministros",["fuel","water","dirty_water","food","herbs","antiseptic"]]],
				"clinic":[["triage","Carro de curas",["cloth","water","dirty_water"]],["medical_locker","Armario clínico",["antiseptic","herbs"]],["staff_room","Personal",["food","wood","scrap","seeds","fuel"]]],
				"warehouse":[["crate","Caja de suministros",["food","water","dirty_water"]],["pallets","Palés",["wood","cloth","scrap","seeds"]],["dispatch","Expedición",["fuel","herbs","antiseptic"]]]
			}.get(kind,[])
			var spots: Array[Vector2] = [Vector2(left+0.55,0.95),Vector2(left+0.65,rear+0.75),Vector2(w-0.80,rear+0.75)]
			for i in range(specs.size()):
				var spec: Array = specs[i]
				container(spec[0],spec[1],Vector3(spots[i].x,0,spots[i].y),Vector3(0.80,1.15,1.02),Color("#807b67"),spec[2])
			furniture("desk",Vector3(w-0.9,0.48,0.90),Vector3(0.8,0.96,0.8),Color("#846f55"),true)
			furniture("bookcaseOpen",Vector3(w-0.65,0.62,minf(d-1.0,2.35)),Vector3(0.62,1.24,0.70),Color("#8a845e"),true,0.0,"display_shelf")
			if room_width>=7.0: furniture("cardboardBoxClosed",Vector3(left+1.6,0.28,1.65),Vector3(0.55,0.56,0.55),Color("#88724e"),true,0.0,"loose_box")
	elif level==-1:
		zone("Depósito subterráneo",Rect2(left,rear,span,length),tint)
		container("basement_stock","Reserva del sótano",Vector3(w-0.80,0,rear+0.75),Vector3(1.05,0.85,1.0),Color("#706047"),["wood","scrap","fuel","dirty_water"])
		furniture("cardboardBoxClosed",Vector3(left+0.72,0.28,0),Vector3(0.62,0.56,0.62),Color("#88724e"),true,0.0,"basement_box")
		furniture("bookcaseOpen",Vector3(left+0.58,0.75,rear+1.0),Vector3(0.72,1.50,1.45),Color("#676258"),true)
	elif level==1:
		if not opening.has_area():
			zone("Habitación superior",Rect2(left,rear,span,d-0.24),tint)
			zone("Distribuidor",Rect2(left,0,span,d-0.24),tint.darkened(0.08))
		if not opening.has_area():
			partition_x(0,left,-0.80,wall_tint)
			partition_x(0,0.80,w-0.24,wall_tint)
			doorway(Vector3(0,0,0),1.60,"upper_door")
		container("upper_locker","Armario superior",Vector3(w-0.75,0,rear+0.75),Vector3(0.92,1.45,1.0),Color("#746a58"),["cloth","food","water","antiseptic"])
		furniture("bedSingle",Vector3(left+0.65,0.38,rear+1.05),Vector3(1.0,0.76,1.90),Color("#756c58"),true)
		if not opening.has_area(): furniture("chair",Vector3(w-0.85,0.44,1.0),Vector3(0.44,0.88,0.44),Color("#73634f"),true,0.0,"upper_chair")
	else:
		zone("Azotea",Rect2(left,rear,span,length),tint)
		box(Vector3(left+1.0,0.62,rear+1.0),Vector3(1.45,1.24,1.25),Color("#5f6966"),true)
		container("roof_cache","Caja de mantenimiento",Vector3(w-0.8,0,rear+0.75),Vector3(1.0,0.7,0.8),Color("#817c66"),["scrap","cloth","wood"])
	if kind=="house" and level==0: Finish.dress(self)
	damage.seal(self)
	atmosphere = Atmosphere.new()
	add_child(atmosphere)
	atmosphere.setup(room_width,kind,site+":"+str(level),seed_value,solid_footprints,room_depth)
	if stairs: install_stairs()

func architectural_window(id: String,at: Vector3,extent: Vector2) -> void:
	var first: int = get_child_count()
	make_window(id,at)
	var cutaway := Node3D.new()
	cutaway.name = "FrontCutaway_"+id
	shell_visuals.append(cutaway)
	var foreground: Array[MeshInstance3D] = []
	for i in range(first,get_child_count()):
		var node := get_child(i) as MeshInstance3D
		if node==null: continue
		var offset: Vector3 = node.position-at
		# Mirror the existing rear-facing visual into the facade-facing cutaway.
		node.position = at+Vector3(offset.x*extent.x/1.17,offset.y if node.position.y<0.1 else offset.y*extent.y/0.45,-offset.z)
		if node.position.y>=0.1: node.scale = Vector3(extent.x/1.17,extent.y/0.45,1)
		if node.position.y>=0.1: foreground.append(node)
	add_child(cutaway)
	# The canonical indoor camera is on the front side: never draw tall window
	# geometry in that cutaway. Keep ground shards and fixture state independent.
	for node in foreground: node.reparent(cutaway)
	cutaway.hide()
	fixture_nodes[id].width = extent.x
	fixture_nodes[id].cutaway = cutaway
	var sill := box(Vector3(at.x,0.71 if floor_id==0 else 1.11,at.z),Vector3(extent.x,0.035,0.22),Color("#777367"),false)
	sill.set_meta("front_window_sill",true)
	shell_visuals.append(sill)

func entry_point() -> Vector2:
	return Vector2(0,room_depth*0.5-0.65)

func entrance_rect() -> Rect2:
	return Rect2(-entrance_width*0.5,room_depth*0.5-0.18,entrance_width,0.12)

func install_stairs() -> void:
	stair_landing = Levels.choose_landing(self)
	if not stair_landing.is_finite(): return
	# Recessed stairwell entrance: the treads are a cutaway visual, while the
	# marked landing stays flat and accessible to the existing player controller.
	var at := Vector3(stair_landing.x,0.025,stair_landing.y)
	box(at,Vector3(1.08,0.025,0.90),Color("#574d40"),false)
	for i in range(5):
		box(at+Vector3(-0.40+float(i)*0.20,0.018+float(i)*0.026,0.0),Vector3(0.19,0.025+float(i)*0.052,0.72),Color("#99836b"),false)
	stair_sign = Label3D.new()
	stair_sign.position = at+Vector3(0,0.9,0)
	stair_sign.text = "Escalera · U / N"
	stair_sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	stair_sign.font_size = 28
	stair_sign.pixel_size = 0.006
	stair_sign.modulate = Color("#e6d4a8")
	add_child(stair_sign)

func near_stairs(at: Vector3) -> bool:
	var p: Vector3 = to_local(at)
	return stair_landing.is_finite() and Vector2(p.x,p.z).distance_to(stair_landing)<=1.05

func refresh_atmosphere(hour: float,weather: int,quality: int) -> void:
	if atmosphere.quality!=quality: atmosphere.set_quality(quality)
	atmosphere.refresh(hour,weather,fixture_nodes)
	if not architecture.is_empty() and floor_id in [0,1]:
		for i in range(atmosphere.windows.size()):
			var id: String = "window_left" if i==0 else "window_right"
			var light: SpotLight3D = atmosphere.windows[i]
			if not fixture_nodes.has(id): light.light_energy = 0.0
			else:
				var at: Vector3 = fixture_nodes[id].at
				light.position = at+Vector3(0,2.05,-0.42)
				light.look_at(to_global(Vector3(at.x*0.55,0.12,-room_depth*0.18)))
	if floor_id==-1:
		atmosphere.fill.light_energy = 0.48
		for light in atmosphere.windows: light.light_energy = 0.0
	elif floor_id==2:
		atmosphere.fill.light_energy = lerpf(0.20,1.2,preload("res://scripts/open_world/environment/ambient_conditions.gd").daylight(hour))
		for light in atmosphere.windows: light.light_energy = 0.0

func pharmacy(walls: Color) -> void:
	zone("Atención al público",Rect2(-4.4,-0.85,8.8,4.75),Color("#a4b4ae"))
	zone("Dispensario",Rect2(-4.4,-3.9,8.8,3.05),Color("#839b91"))
	partition_x(-0.85,-4.41,1.40,walls)
	partition_x(-0.85,3.0,4.41,walls)
	doorway(Vector3(2.2,0,-0.85),1.60,"dispensary")
	container("counter","Vitrina",Vector3(-3.42,0,2.25 if variation.plan>=2 else 1.15),Vector3(0.72,1.0,1.8),Color("#87aaa2"),["food","cloth","seeds"])
	container("medicine","Estante de medicamentos",Vector3(-2.65,0,-3.44),Vector3(2.3,1.55,0.58),Color("#c4d0ba"),["antiseptic","herbs"])
	container("cold_storage","Nevera de farmacia",Vector3(3.61,0,-2.32),Vector3(0.95,1.50,0.95),Color("#83a299"),["water","dirty_water","wood","scrap","fuel"])

func hardware() -> void:
	zone("Exhibición de herramientas",Rect2(-4.4,-2.15,8.8,6.05),Color("#93816a"))
	zone("Depósito de materiales",Rect2(-4.4,-3.9,8.8,1.75),Color("#786b58"))
	partition_x(-2.15,-4.41,-3.0,Color("#9c8965"))
	partition_x(-2.15,-1.4,4.41,Color("#9c8965"))
	doorway(Vector3(-2.2,0,-2.15),1.6,"materials")
	furniture("bookcaseOpen",Vector3(-0.78,0.55,0.3 if variation.plan>=2 else -0.65),Vector3(0.78,1.10,1.7),Color("#9e8354"),true,PI*0.5,"display_shelf")
	box(Vector3(1.55,0.62,-2.73),Vector3(1.35,1.24,0.47),Color("#b09362"),true)
	container("fasteners","Cajones de herramientas",Vector3(-3.68,0,-0.75),Vector3(0.82,1.12,2.3),Color("#817c6d"),["scrap","cloth"])
	container("materials","Estiba de materiales",Vector3(-2.39,0,-3.27),Vector3(2.07,0.8,0.9),Color("#917450"),["wood","seeds"])
	container("chemicals","Armario de suministros",Vector3(3.62,0,0.05),Vector3(0.92,1.52,1.35),Color("#756942"),["fuel","water","dirty_water","food","herbs","antiseptic"])

func warehouse() -> void:
	zone("Carga y descarga",Rect2(-5.4,0.5,10.8,3.4),Color("#777672"))
	zone("Almacenamiento",Rect2(-5.4,-3.9,7.7,4.4),Color("#68675f"))
	zone("Expedición",Rect2(2.3,-3.9,3.1,4.4),Color("#8a897d"))
	# Marked warehouse aisle; the loading floor stays at one elevation.
	for side in [-1.0,1.0]:
		box(Vector3(side*1.12,0.023,-0.8),Vector3(0.075,0.008,5.5),Color("#b2a16a"),false)
	furniture("cardboardBoxClosed",Vector3(-4.6,0.36,-0.9 if variation.plan>=2 else -0.30),Vector3(0.72,0.72,0.66),Color("#8b7051"),true,0.0,"loose_box")
	box(Vector3(4.83,0.48,-2.9),Vector3(0.8,0.96,1.3),Color("#786154"),true)
	container("crate","Caja de suministros",Vector3(-4.1,0,1.75),Vector3(1.4,1.0,0.75),Color("#706046"),["food","water","dirty_water"])
	container("pallets","Palés de carga",Vector3(-3.6,0,-2.65),Vector3(2.15,1.2,1.45),Color("#8b7051"),["wood","cloth","scrap","seeds"])
	container("dispatch","Gabinete de expedición",Vector3(3.85,0,1.6 if variation.plan>=2 else 0.22),Vector3(1.12,1.33,1.14),Color("#6c7471"),["fuel","herbs","antiseptic"])

func clinic(walls: Color) -> void:
	zone("Recepción",Rect2(-4.4,-0.5,8.8,4.4),Color("#899d9a"))
	zone("Sala de personal",Rect2(-4.4,-3.9,4.4,3.4),Color("#91a69d"))
	zone("Consultorio",Rect2(0,-3.9,4.4,3.4),Color("#a5b5a9"))
	partition_z(0,-3.91,-0.5,walls)
	partition_x(-0.5,-4.41,-3.0,walls)
	partition_x(-0.5,-1.5,1.0,walls)
	partition_x(-0.5,2.5,4.41,walls)
	doorway(Vector3(-2.25,0,-0.5),1.5,"staff")
	doorway(Vector3(1.75,0,-0.5),1.5,"consultation")
	furniture("bedSingle",Vector3(2.7,0.4,-1.5),Vector3(1.02,0.8,1.9),Color("#d3d4bd"),true)
	furniture("desk",Vector3(-2.8,0.5,2.25 if variation.plan>=2 else 1.15),Vector3(2.1,1.0,0.62),Color("#76968c"),true)
	furniture("computerScreen",Vector3(-3.18,1.18,2.25 if variation.plan>=2 else 1.15),Vector3(0.40,0.36,0.19),Color("#414b48"),false)
	container("triage","Carro de curas",Vector3(3.55,0,1.7 if variation.plan>=2 else 0.48),Vector3(0.7,0.95,0.8),Color("#b9c9be"),["cloth","water","dirty_water"])
	container("medical_locker","Armario clínico",Vector3(2.66,0,-3.48),Vector3(1.23,1.49,0.55),Color("#688c83"),["antiseptic","herbs"])
	container("staff_room","Armario de personal",Vector3(-3.05,0,-2.78),Vector3(1.25,1.45,0.85),Color("#798881"),["food","wood","scrap","seeds","fuel"])

## Cutaway partitions have real thickness; doorways leave at least 1.4m.
func partition_x(z: float,left: float,right: float,tint: Color) -> void:
	if right-left<0.05: return
	var wall = box(Vector3((left+right)*0.5,0.66,z),Vector3(right-left,1.32,0.16),tint,true)
	var mat = Photo.architecture("plaster_worn",tint.lightened(0.12),2.0)
	if mat!=null: wall.material_override = mat
	box(Vector3((left+right)*0.5,1.33,z),Vector3(right-left,0.045,0.19),Color("#777367"),false)

func partition_z(x: float,front: float,back: float,tint: Color) -> void:
	if back-front<0.05: return
	var wall = box(Vector3(x,0.66,(front+back)*0.5),Vector3(0.16,1.32,back-front),tint,true)
	var mat = Photo.architecture("plaster_worn",tint.lightened(0.12),2.0)
	if mat!=null: wall.material_override = mat
	box(Vector3(x,1.33,(front+back)*0.5),Vector3(0.19,0.045,back-front),Color("#777367"),false)

func doorway(at: Vector3,width: float,id: String) -> void:
	# Open jambs/threshold; no invisible collision across the opening.
	for side in [-1.0,1.0]:
		box(at+Vector3(side*(width*0.5+0.025),0.66,0),Vector3(0.055,1.32,0.19),Color("#76634f"),false)
	box(at+Vector3.UP*0.018,Vector3(width,0.026,0.21),Color("#746957"),false)
	var leaf = box(at+Vector3.UP*0.66,Vector3(width-0.04,1.32,0.095),Color("#78634d"),false)
	var actual: Vector3 = Variation.point(at,variation.plan) if placing_plan else at
	var body = StaticBody3D.new()
	body.position = actual+Vector3.UP*0.66
	add_child(body)
	var shape = collider(body,Vector3(width-0.04,1.32,0.095))
	var bar = box(at+Vector3(0,0.76,0.09),Vector3(width-0.06,0.13,0.075),Color("#91704f"),false)
	fixture_nodes[id] = {"at":actual,"width":width,"leaf":leaf,"shape":shape,"bar":bar,"title":fixture_title(id),"state":"open"}
	set_fixture(id,"open")

func fixture_title(id: String) -> String:
	return {"kitchen":"Puerta de cocina","bedroom":"Puerta de dormitorio","stockroom":"Puerta de depósito","dispensary":"Puerta de dispensario","materials":"Puerta de depósito","staff":"Puerta de personal","consultation":"Puerta de consultorio","window_left":"Ventana izquierda","window_right":"Ventana derecha"}.get(id,"Puerta")

func make_window(id: String,at: Vector3) -> void:
	# The perimeter remains solid: this stage models the window state,
	# not a traversal opening to the separately loaded exterior.
	for side in [-1.0,1.0]:
		box(at+Vector3(side*0.642,0,0),Vector3(0.076,0.62,0.055),Color("#655d4d"),false)
		box(at+Vector3(0,side*0.274,0),Vector3(1.21,0.072,0.055),Color("#655d4d"),false)
	var pane = box(at+Vector3(0,0,0.038),Vector3(1.17,0.45,0.027),Color("#5d8a92"),false)
	box(at+Vector3(0,0,0.065),Vector3(0.05,0.50,0.034),Color("#756856"),false)
	var dark = box(at+Vector3(0,0,-0.004),Vector3(1.19,0.48,0.045),Color("#2f3732"),false)
	dark.position.z = at.z+0.033
	# Open/broken shows the dark recess; intact glass sits in front.
	pane.position.z = at.z+0.065
	var bar = box(at+Vector3(0,0,0.10),Vector3(1.27,0.19,0.055),Color("#987350"),false)
	var fragments: Array[MeshInstance3D] = []
	for side in [-1.0,1.0]:
		var shard = box(at+Vector3(side*0.43,-0.12,0.09),Vector3(0.23,0.14,0.025),Color("#749398"),false)
		shard.rotation.z = side*0.42
		fragments.append(shard)
	var glass: Array[MeshInstance3D] = []
	for i in range(5):
		var piece = box(Vector3(at.x+cos(i*2.4)*0.32,0.036,at.z+0.20+float(i%3)*0.09),Vector3(0.08+float(i%2)*0.045,0.012,0.055),Color("#829d9c"),false)
		piece.rotation.y = i*1.8
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		glass.append(piece)
	fixture_nodes[id] = {"at":Vector3(at.x,0,at.z),"width":1.25,"leaf":pane,"recess":dark,"bar":bar,"fragments":fragments,"glass":glass,"title":fixture_title(id),"state":"closed"}
	set_fixture(id,"closed")

func set_fixture(id: String,state: String) -> void:
	if not fixture_nodes.has(id): return
	var entry: Dictionary = fixture_nodes[id]
	entry.state = state
	entry.bar.visible = state=="barred"
	if id.begins_with("window_"):
		entry.leaf.visible = state in ["closed","barred"]
		entry.recess.visible = state in ["open","broken"]
		for shard in entry.fragments: shard.visible = state=="broken"
		for shard in entry.glass: shard.visible = state=="broken"
		return
	var leaf: MeshInstance3D = entry.leaf
	var at: Vector3 = entry.at
	var half: float = (float(entry.width)-0.04)*0.5
	leaf.visible = state!="broken"
	leaf.rotation.y = PI*0.5 if state=="open" else 0.0
	leaf.position = at+Vector3(half if state=="open" else 0.0,0.66,-half if state=="open" else 0.0)
	entry.shape.set_deferred("disabled",state in ["open","broken"])

func restore_fixtures(states: Dictionary) -> void:
	for id in fixture_nodes: set_fixture(id,states.get(id,"closed" if id.begins_with("window_") else "open"))

func nearby_fixture(at: Vector3,actor: CollisionObject3D = null) -> String:
	var local: Vector3 = to_local(at)
	var best: String = ""
	var distance: float = 1.25
	for id in fixture_nodes:
		var entry: Dictionary = fixture_nodes[id]
		var p: Vector3 = entry.at
		var target = Vector3(clampf(local.x,p.x-float(entry.width)*0.5,p.x+float(entry.width)*0.5),0.65,p.z)
		var d: float = Vector2(local.x,local.z).distance_to(Vector2(target.x,target.z))
		if d>=distance: continue
		# A fixture can be targeted from either side of its own door, but
		# other furniture and partitions obstruct the interaction.
		var query = PhysicsRayQueryParameters3D.create(to_global(Vector3(local.x,0.65,local.z)),to_global(target))
		if actor!=null: query.exclude = [actor.get_rid()]
		var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
		if not hit.is_empty() and (not entry.has("shape") or hit.collider!=entry.shape.get_parent()): continue
		best = id
		distance = d
	return best

func blocks_close(id: String,at: Vector3) -> bool:
	var local: Vector3 = to_local(at)
	var point: Vector3 = Vector3(0,0,room_depth*0.5-0.08) if id=="entrance" else fixture_nodes[id].at
	var width: float = entrance_width if id=="entrance" else float(fixture_nodes[id].width)
	return absf(local.x-point.x)<width*0.5+0.34 and absf(local.z-point.z)<0.42

## Weathered ceramic in wet rooms, shared by tint. World coordinates keep joints
## consistent across the separate cutaway zone slabs.
static func tile_floor(tint: Color) -> Material:
	if tiled_materials.has(tint): return tiled_materials[tint]
	var source: Texture2D = Photo.architecture_texture("plaster_worn","albedo")
	if source==null: return Photo.architecture("plaster_worn",tint,1.6)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/interior_tiles.gdshader")
	mat.set_shader_parameter("stone",source)
	mat.set_shader_parameter("tint",tint)
	tiled_materials[tint] = mat
	return mat

func zone(title: String,rect: Rect2,tint: Color) -> void:
	zones.append({"title":title,"rect":rect})
	if placing_plan: zones[-1].rect = Variation.region(rect,variation.plan)
	var center: Vector2 = rect.get_center()
	var surface = box(Vector3(center.x,0.008,center.y),Vector3(rect.size.x,0.012,rect.size.y),tint,false)
	var tiled: bool = floor_id>=0 and floor_id!=2 and (title=="Cocina" or room_kind in ["clinic","pharmacy"])
	var mat: Material = tile_floor(tint.lightened(0.18)) if tiled else Photo.architecture("wood_planks" if room_kind=="house" else "plaster_worn",tint.lightened(0.18),2.3)
	if mat!=null: surface.material_override = mat
	surface.set_meta("floor_finish","ceramic" if tiled else "wood" if room_kind=="house" else "concrete")

func zone_at(at: Vector3) -> String:
	var local: Vector3 = to_local(at)
	for entry in zones:
		if entry.rect.has_point(Vector2(local.x,local.z)): return entry.title
	return "Entrada"

func furniture(key: String,at: Vector3,size: Vector3,tint: Color,solid: bool,yaw: float = 0.0,movable_id: String = "") -> MeshInstance3D:
	var node = box(at,size,tint,solid)
	if solid and not movable_id.is_empty(): damage.register(movable_id,node,solid_footprints[-1],solid_footprints.size()-1)
	var visual = Furniture.fit(node,key,size,yaw*Variation.side(variation.plan) if placing_plan else yaw,Variation.PALETTES[variation.palette])
	furniture_count += 1
	node.set_meta("furniture_key",key)
	if visual!=null:
		node.mesh = null
		authored_count += 1
	return node

func container(slot: String,title: String,at: Vector3,size: Vector3,tint: Color,items: Array) -> void:
	var key: String = {"pantry":"bookcaseOpen","wardrobe":"bookcaseClosedDoors","cabinet":"kitchenCabinet","cooler":"kitchenFridge","shelves":"bookcaseOpen","stockroom":"cardboardBoxClosed","crate":"cardboardBoxClosed","counter":"kitchenCabinet","medicine":"bookcaseOpen","cold_storage":"kitchenFridge","fasteners":"cabinetBedDrawer","materials":"cardboardBoxOpen","chemicals":"bookcaseClosedDoors","pallets":"cardboardBoxClosed","dispatch":"bookcaseClosedDoors","triage":"bathroomCabinet","medical_locker":"bookcaseClosedDoors","staff_room":"bookcaseClosedDoors"}.get(slot,"bookcaseOpen")
	var node := furniture(key,at+Vector3.UP*size.y*0.5,size,tint,true,PI*0.5 if size.z>size.x else 0.0)
	var label := Label3D.new()
	label.text = title
	label.position = Vector3.UP*(size.y*0.5+0.22)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 28
	label.pixel_size = 0.0065
	label.modulate = Color("#e0d9b9")
	label.outline_size = 5
	label.hide()
	node.add_child(label)
	var actual: Vector3 = Variation.point(at,variation.plan) if placing_plan else at
	containers.append({"slot":slot,"label":label,"title":title,"at":actual,"items":items,"size":size})
	# Small surface details are visual only and stay inside the supporting
	# footprint. Do not add more searchable containers or collision shapes.
	if variation.decor==1 and slot in ["cabinet","counter","dispatch","triage","fasteners"]:
		add_surface_detail(node,"books",Vector3(0.0,size.y*0.5+0.055,0),Vector3(minf(size.x*0.55,0.28),0.10,minf(size.z*0.55,0.20)))
	elif variation.decor==2 and slot in ["stockroom","crate","materials","pallets"]:
		add_surface_detail(node,"cardboardBoxOpen",Vector3(0.0,size.y*0.5+0.10,0),Vector3(minf(size.x*0.45,0.30),0.20,minf(size.z*0.45,0.28)))

func add_surface_detail(parent: Node3D,key: String,at: Vector3,size: Vector3) -> void:
	var holder = Node3D.new()
	parent.add_child(holder)
	holder.position = at
	if Furniture.fit(holder,key,size,0.0,Variation.PALETTES[variation.palette])!=null:
		decor_count += 1
	else: holder.free()

## Interact with the closest face of furniture rather than its centre.
## A wall or other furniture still blocks the line of sight.
func nearest(at: Vector3,actor: CollisionObject3D = null) -> Dictionary:
	var local: Vector3 = to_local(at)
	var best: Dictionary = {}
	var distance: float = INTERACTION_REACH
	for entry in containers:
		var size: Vector3 = entry.size
		var center: Vector3 = entry.at
		var target = Vector3(clampf(local.x,center.x-size.x*0.5+0.02,center.x+size.x*0.5-0.02),clampf(0.65,0.08,size.y-0.02),clampf(local.z,center.z-size.z*0.5+0.02,center.z+size.z*0.5-0.02))
		var reach: float = Vector2(local.x,local.z).distance_to(Vector2(target.x,target.z))
		if reach>=distance: continue
		var query = PhysicsRayQueryParameters3D.create(to_global(Vector3(local.x,0.65,local.z)),to_global(target))
		if actor!=null: query.exclude = [actor.get_rid()]
		var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
		if not hit.is_empty() and hit.collider!=entry.label.get_parent().get_child(0): continue
		distance = reach
		best = entry
	return best

func near_exit(at: Vector3) -> bool:
	return floor_id==0 and to_local(at).distance_to(Vector3(0,0,room_depth*0.5-0.55))<1.55

func highlight(nearby: Dictionary) -> void:
	var slot: String = nearby.get("slot","")
	if selected_slot==slot: return
	selected_slot = slot
	for entry in containers: entry.label.visible = entry.slot==slot

func apply_exploration_story(landmark: String,history: String) -> void:
	var sites = preload("res://scripts/open_world/generation/exploration_sites.gd")
	var info: Dictionary = sites.PROFILES.get(landmark,{})
	if info.is_empty(): return
	for entry in containers:
		if entry.slot!=info.slot: continue
		var node: Node3D = entry.label.get_parent()
		var size: Vector3 = entry.size
		var key: String = "cardboardBoxOpen" if history in ["ransacked","evacuated"] else "books"
		add_surface_detail(node,key,Vector3(0,size.y*0.5+0.075,0),Vector3(minf(size.x*0.55,0.36),0.14,minf(size.z*0.55,0.28)))
		set_meta("exploration_story",landmark)
		break

func show_searched(slots: Dictionary) -> void:
	for entry in containers:
		entry.label.text = entry.title+(" · revisado" if slots.has(entry.slot) else "")

func show_reinforcement(strength: int) -> void:
	for i in range(reinforcement.size()): reinforcement[i].visible = entrance_state=="barred" and i<strength

func set_continuous_cutaway(active: bool,near:Vector3=Vector3.ZERO) -> void:
	for node in shell_visuals:
		var normal:Vector3=node.get_meta("continuous_wall_normal",Vector3.ZERO)
		# Far walls are rendered by the original architecture; only camera-facing
		# walls use a low cut section. Collision children retain their transforms.
		node.visible = active and normal.dot(near)>0.1
		if not node.visible: continue
		if not node.has_node("ContinuousLowWall"):
			var wall_size:Vector3=Vector3.ZERO
			for child in node.get_children():
				if child is StaticBody3D:
					wall_size=child.get_child(0).shape.size
				elif child is MeshInstance3D: child.hide()
			if wall_size==Vector3.ZERO: continue
			var low:=MeshInstance3D.new()
			low.name="ContinuousLowWall"
			var cut:=BoxMesh.new()
			cut.size=Vector3(wall_size.x,0.45,wall_size.z)
			low.mesh=cut
			low.material_override=node.material_override
			low.position.y=0.225-node.position.y
			node.mesh=null
			node.add_child(low)
	door_mesh.visible=entrance_state!="broken"
	for light in atmosphere.windows: light.visible = active
	atmosphere.fill.visible = active

func set_door(state: String) -> void:
	entrance_state = state
	entrance_bar.visible = state=="barred"
	if state!="barred": show_reinforcement(0)
	door_mesh.visible = state!="broken"
	door_mesh.rotation.y = PI*0.5 if state=="open" else 0.0
	door_mesh.position = Vector3(-entrance_width*0.46 if state=="open" else 0.0,entrance_height*0.5,room_depth*0.5-0.08-entrance_width*0.46 if state=="open" else room_depth*0.5-0.08)
	door_shape.set_deferred("disabled",state in ["open","broken"])

func box(at: Vector3,size: Vector3,tint: Color,solid: bool) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	node.mesh = mesh
	if not flat_materials.has(tint):
		var material := StandardMaterial3D.new()
		material.albedo_color = tint
		material.roughness = 0.95
		flat_materials[tint] = material
	node.material_override = flat_materials[tint]
	if placing_plan: at = Variation.point(at,variation.plan)
	node.position = at
	add_child(node)
	if solid:
		if at.y+size.y*0.5>0.05:
			solid_footprints.append(Rect2(Vector2(at.x-size.x*0.5,at.z-size.z*0.5),Vector2(size.x,size.z)))
		var body := StaticBody3D.new()
		collider(body,size)
		node.add_child(body)
	return node

func collider(body: StaticBody3D,size: Vector3) -> CollisionShape3D:
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)
	return collision
