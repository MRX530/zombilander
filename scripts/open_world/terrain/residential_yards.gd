extends RefCounted
## Fixed, history-dependent domestic yards. No new loot or population.
const Yard = preload("res://scripts/open_world/terrain/yard_dressing.gd")
const History = preload("res://scripts/open_world/generation/site_history.gd")
const Grid = preload("res://scripts/open_world/core/chunk_coordinates.gd")
const Photo = preload("res://scripts/open_world/terrain/photographic_surfaces.gd")
const Spec = preload("res://resources/open_world/scale_v3.tres")
const HouseModel = preload("res://scripts/open_world/terrain/house_model.gd")
const LIMIT: int = 12
static var meshes: Dictionary = {}

static func safe(rect: Rect2,cell: Vector2i,buildings: Array,roads,prior: Array) -> bool:
	# Full footprint plus walking clearance; no placement across road or front door.
	for point in [rect.position,rect.end,Vector2(rect.position.x,rect.end.y),Vector2(rect.end.x,rect.position.y),rect.get_center()]:
		if roads.distance_at(point.x,point.y)<6.5 or not Yard.clear_point(point,cell,buildings,[],[],0.65): return false
		if cell.x==1 and absf(point.x-48.0)<2.1: return false
	for record in prior:
		if rect.grow(0.45).intersects(record.rect): return false
	return true

static func property_clear(rect:Rect2,id:String,data:Dictionary)->bool:
	var plans:Dictionary=data.get("parcel_plan",{})
	if plans.is_empty():return true
	if not plans.has(id) or not plans[id].rect.encloses(rect):return false
	for rec in plans.values():
		for path in rec.access:
			if rect.grow(.25).intersects(path):return false
	return true

static func patios(cell: Vector2i,data: Dictionary,roads) -> Array[Rect2]:
	var result: Array[Rect2] = []
	for lot in data.buildings:
		if lot.kind!="house" or not lot.get("scale_v3",false): continue
		var size: Vector3 = Spec.dimensions("house",lot.variant)
		var center: Vector2 = lot.position-lot.facing*(size.z*0.5+2.2)
		var rect := Rect2(center-Vector2(1.75,1.05),Vector2(3.5,2.1))
		if property_clear(rect,lot.id,data) and safe(rect,cell,data.buildings,roads,[]): result.append(rect)
	return result

static func layout(cell: Vector2i,data: Dictionary,roads,seed_value: int,trees: Array = [],props: Array = []) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for lot in data.buildings:
		if lot.kind!="house": continue
		if not lot.get("scale_v3",false):
			if lot.has("court_rect"):
				var property:Dictionary=data.get("parcel_plan",{}).get(lot.id,{})
				if property.is_empty() or property.get("court_reserved",false):
					var start:int=result.size()
					regional_layout(result,lot,cell,data.buildings,roads,seed_value,trees,props)
					if not property.is_empty():
						for index in range(result.size()-1,start-1,-1):
							if not property.rect.encloses(result[index].rect):result.remove_at(index)
			continue
		var history: String = History.describe(seed_value,lot.id,lot.kind)
		var size: Vector3 = Spec.dimensions("house",lot.variant)
		var front: Vector2 = lot.facing
		var side := Vector2(front.y,-front.x)
		var sign_value: float = -1.0 if posmod(hash(lot.id),2)==0 else 1.0
		var kinds: Array = {"intact":["planter","cistern","wash"],"evacuated":["wash","planter","boundary"],"ransacked":["boundary","cistern","planter"],"abandoned":["planter","boundary","wash"]}[history]
		for kind in kinds:
			if result.size()>=LIMIT: return result
			var extent: Vector2 = {"planter":Vector2(1.65,1.05),"cistern":Vector2(0.84,0.84),"wash":Vector2(1.15,0.90),"boundary":Vector2(2.15,0.38)}[kind]
			var candidates: Array[Vector2] = []
			# A domestic yard belongs behind the house first. Side locations are
			# fallbacks for narrow parcels, not a generic street decoration.
			for depth in [2.1,3.9,5.5]:
				for lateral in [0.0,-0.33,0.33]:
					candidates.append(lot.position-front*(size.z*0.5+float(depth))+side*size.x*float(lateral))
			for side_sign in [sign_value,-sign_value]:
				for along in [-0.30,0.24,-0.05,0.42]:
					candidates.append(lot.position+side*float(side_sign)*(size.x*0.5+1.85)+front*size.z*float(along))
			# Compact fallback positions inside the actual reserved margin.
			var property:Dictionary=data.get("parcel_plan",{}).get(lot.id,{})
			if not property.is_empty():
				var bounds:Rect2=property.rect
				for ix in range(9):
					for iz in range(9):
						var at:Vector2=bounds.position+extent*.5+(bounds.size-extent)*Vector2(float(ix)/8.0,float(iz)/8.0)
						candidates.append(at)
			for p in candidates:
				var rect := Rect2(p-extent*0.5,extent)
				if not property_clear(rect,lot.id,data) or not safe(rect,cell,data.buildings,roads,result): continue
				result.append({"site":lot.id,"history":history,"kind":kind,"rect":rect})
				break
	return result

## The side court already passed road and parcel clearance. Use its outer
## edge for short boundary segments and leave a central walking gap.
static func regional_layout(result:Array[Dictionary],lot:Dictionary,cell:Vector2i,buildings:Array,roads,seed_value:int,trees:Array,props:Array)->void:
	var court:Rect2=lot.court_rect
	var front:Vector2=lot.facing
	var side:=Vector2(-front.y,front.x)
	var outward:Vector2=side*signf((court.get_center()-lot.position).dot(side))
	var width:float=court.size.dot(side.abs())
	var depth:float=court.size.dot(front.abs())
	var history:String=History.describe(seed_value,lot.id,lot.kind)
	var style:int=posmod(hash([lot.id,0x6212]),3)
	for sign_value in [-1.0,1.0]:
		if result.size()>=LIMIT:return
		var length:float=minf(1.65,(depth-1.45)*.5)
		if length<.65:continue
		var p:Vector2=court.get_center()+outward*(width*.5-.20)+front*sign_value*(depth*.5-length*.5-.10)
		var span:Vector2=front.abs()*length+side.abs()*.24
		var rect:=Rect2(p-span*.5,span)
		if regional_safe(rect,cell,buildings,roads,result,trees,props):
			result.append({"site":lot.id,"history":history,"kind":"regional_fence","rect":rect,"axis":front,"style":style})
	if width>=2.0 and result.size()<LIMIT:
		var p:Vector2=court.get_center()-front*(depth*.5-.56)-outward*(width*.12)
		var rect:=Rect2(p-Vector2(.39,.39),Vector2(.78,.78))
		if regional_safe(rect,cell,buildings,roads,result,trees,props):
			result.append({"site":lot.id,"history":history,"kind":"regional_tank","rect":rect})

static func regional_safe(rect:Rect2,cell:Vector2i,buildings:Array,roads,prior:Array,trees:Array,props:Array)->bool:
	for p in [rect.position,rect.end,Vector2(rect.position.x,rect.end.y),Vector2(rect.end.x,rect.position.y),rect.get_center()]:
		if roads.reserved(p.x,p.y,.25) or not Yard.clear_point(p,cell,buildings,trees,props,.30):return false
	for r in prior:
		if rect.grow(.30).intersects(r.rect):return false
	return true

static func shared_mesh(kind: String) -> Mesh:
	if meshes.has(kind): return meshes[kind]
	var mesh: Mesh
	if kind=="box":
		mesh = BoxMesh.new()
	elif kind=="drum":
		var cylinder := CylinderMesh.new()
		cylinder.radial_segments = 16
		cylinder.rings = 1
		cylinder.height = 1.0
		mesh = cylinder
	else:
		# Bent broad leaves, not green cubes. Two surfaces per leaf ridge.
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in range(7):
			var angle: float = float(i)*TAU/7.0
			var outward := Vector3(cos(angle),0,sin(angle))
			var across := Vector3(-sin(angle),0,cos(angle))
			var tip: Vector3 = outward*0.45+Vector3.UP*(0.34+0.06*float(i%3))
			var ridge: Vector3 = outward*0.20+Vector3.UP*0.42
			var left: Vector3 = ridge+across*0.105-Vector3.UP*0.035
			var right: Vector3 = ridge-across*0.105-Vector3.UP*0.035
			for p in [Vector3.ZERO,left,ridge,left,tip,ridge,Vector3.ZERO,ridge,right,ridge,tip,right]: st.add_vertex(p)
		st.generate_normals()
		mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.94
	if kind=="leaf": mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	else:
		mat.albedo_texture = Photo.architecture_texture("metal" if kind=="drum" else "plaster_worn","albedo")
		mat.uv1_triplanar = true
		mat.uv1_scale = Vector3.ONE*1.8
	mesh.surface_set_material(0,mat)
	meshes[kind] = mesh
	return mesh

static func part(groups: Dictionary,kind: String,center: Vector3,size: Vector3,tint: Color,yaw: float = 0.0) -> void:
	if not groups.has(kind): groups[kind] = []
	groups[kind].append({"transform":Transform3D(Basis(Vector3.UP,yaw).scaled(size),center),"color":tint})

static func solid(chunk: Node3D,rect: Rect2,origin: Vector2,base: float,height: float) -> void:
	var body := StaticBody3D.new()
	body.set_meta("yard_solid",true)
	var shape := BoxShape3D.new()
	shape.size = Vector3(rect.size.x,height,rect.size.y)
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	var p: Vector2 = rect.get_center()-origin
	body.position = Vector3(p.x,base+height*0.5,p.y)
	chunk.add_child(body)
	var rects: Array = chunk.get_meta("town_solids",[])
	rects.append(rect)
	chunk.set_meta("town_solids",rects)

static func decorate(chunk: Node3D,cell: Vector2i,data: Dictionary,field,roads,trees:Array=[],props:Array=[],sampler:Callable=Callable()) -> void:
	var records: Array[Dictionary] = layout(cell,data,roads,field.world_seed,trees,props)
	chunk.set_meta("residential_yards",records)
	if records.is_empty(): return
	var origin: Vector2 = Vector2(cell)*Grid.CHUNK_SIZE
	var groups: Dictionary = {}
	for record in records:
		var rect: Rect2 = record.rect
		var p: Vector2 = rect.get_center()
		var base: float = float(sampler.call(p)) if sampler.is_valid() else Yard.surface_height(field,p)
		var c := Vector3(p.x-origin.x,base,p.y-origin.y)
		var worn: bool = record.history in ["abandoned","ransacked"]
		var concrete := Color("#9a9180") if not worn else Color("#786f5e")
		var soil := Color("#544735")
		var height: float = 0.32
		# The authored tile lot replaces only the visual fixtures, not the
		# original world-aligned collision or navigation records.
		if record.site=="building:-1:0:0" and field.world_seed==194 and load("res://scripts/open_world/terrain/house_tile_variant.gd").enabled:
			height={"planter":.335,"wash":.82,"boundary":.23,"cistern":1.035}[record.kind]
			solid(chunk,rect,origin,base,height)
			continue
		if record.kind=="regional_fence":
			var axis:Vector2=record.axis
			var length:float=rect.size.dot(axis.abs())
			var yaw:float=-atan2(axis.y,axis.x)
			var style:int=record.style
			var base_height:float=.92 if style==0 else .28
			var top:float=.99 if style==0 else 1.25
			# Keep a buried footing on sloping terrain, with a physical cap.
			var low:float=base
			for point in [rect.position,rect.end,Vector2(rect.position.x,rect.end.y),Vector2(rect.end.x,rect.position.y)]:
				low=minf(low,float(sampler.call(point)) if sampler.is_valid() else Yard.surface_height(field,point))
			var sink:float=base-low+.06
			part(groups,"box",c+Vector3.UP*((base_height-sink)*.5),Vector3(length,base_height+sink,.24),concrete,yaw)
			if style==0:
				var n:int=maxi(2,ceili(length/.36))
				for i in range(n):
					var x:float=-length*.5+(float(i)+.5)*length/float(n)
					part(groups,"box",c+Vector3(axis.x*x,.92,axis.y*x),Vector3(length/float(n)-.016,.08 if worn and i%3==1 else .14,.24),concrete.lightened(.08),yaw)
			else:
				var finish:=Color("#48504a") if style==1 else Color("#75614a")
				var n:int=maxi(4,ceili(length/.15))
				for i in range(n):
					var x:float=-length*.5+(float(i)+.5)*length/float(n)
					var h:float=.82 if worn and i%5==1 else .97
					part(groups,"box",c+Vector3(axis.x*x,.28+h*.5,axis.y*x),Vector3(.035 if style==1 else .105,h,.055),finish,yaw)
				for y in [.52,1.12]:part(groups,"box",c+Vector3.UP*y,Vector3(length,.055,.08),finish,yaw)
			solid(chunk,rect,origin,base-sink,top+sink)
			continue
		elif record.kind=="regional_tank":
			part(groups,"box",c+Vector3.UP*.07,Vector3(.78,.14,.78),concrete)
			part(groups,"drum",c+Vector3.UP*.53,Vector3(.68,.78,.68),Color("#596c6d"))
			for y in [.23,.52,.81]:part(groups,"drum",c+Vector3.UP*y,Vector3(.72,.055,.72),Color("#424f4d"))
			part(groups,"drum",c+Vector3.UP*.94,Vector3(.72,.06,.72),Color("#7e8170"))
			height=.97
		elif record.kind=="planter":
			# Low masonry sides, inset soil, varied vegetation, no infinite food.
			part(groups,"box",c+Vector3.UP*0.12,Vector3(rect.size.x,0.24,rect.size.y),concrete)
			part(groups,"box",c+Vector3.UP*0.25,Vector3(rect.size.x-0.18,0.08,rect.size.y-0.18),soil)
			for side_sign in [-1.0,1.0]:
				part(groups,"box",c+Vector3(0,0.285,side_sign*(rect.size.y*0.5-0.075)),Vector3(rect.size.x,0.10,0.15),concrete.lightened(0.12))
				part(groups,"box",c+Vector3(side_sign*(rect.size.x*0.5-0.075),0.285,0),Vector3(0.15,0.10,rect.size.y-0.30),concrete.lightened(0.12))
			for i in range(6):
				if record.site=="building:-1:0:0" and field.world_seed==194 and load("res://scripts/open_world/terrain/house_tile_variant.gd").enabled:continue
				var at := c+Vector3((float(i%3)-1.0)*0.46,0.29,(float(int(float(i)/3.0))-0.5)*0.42)
				var tone: Color = [Color("#536c38"),Color("#77894b"),Color("#465f38")][i%3]
				if worn: tone = tone.lerp(Color("#8c8153"),0.38)
				part(groups,"leaf",at,Vector3.ONE*(0.48+0.09*float(i%3)),tone,float(i)*2.1)
			height = 0.335
		elif record.kind=="cistern":
			part(groups,"box",c+Vector3.UP*0.08,Vector3(0.84,0.16,0.84),concrete)
			var color := Color("#536e76") if not worn else Color("#737b65")
			part(groups,"drum",c+Vector3.UP*0.57,Vector3(0.72,0.84,0.72),color)
			for y in [0.22,0.52,0.90]: part(groups,"drum",c+Vector3.UP*y,Vector3(0.76,0.065,0.76),color.darkened(0.25))
			part(groups,"drum",c+Vector3.UP*1.0,Vector3(0.76,0.07,0.76),color.lightened(0.12))
			height = 1.035
		elif record.kind=="wash" and field.world_seed==194 and HouseModel.preview_enabled and (record.site==HouseModel.SITE or (record.site=="building:-1:0:0" and load("res://scripts/open_world/terrain/house_tile_variant.gd").enabled)):
			# Same physical footprint and height, a real hollow concrete wash basin.
			# A domestic repair story: discoloured bowl, old towel and steel faucet.
			var plaster:=Color("#9b9785")
			var dark:=Color("#6d6e62")
			for side_sign in [-1.0,1.0]:
				part(groups,"box",c+Vector3(side_sign*.40,.30,0),Vector3(.21,.60,.71),concrete)
			part(groups,"box",c+Vector3.UP*.63,Vector3(1.10,.15,.82),dark)
			for side in [-1.0,1.0]:
				part(groups,"box",c+Vector3(side*.49,.745,0),Vector3(.12,.15,.84),plaster)
				part(groups,"box",c+Vector3(0,.745,side*.35),Vector3(.90,.15,.12),plaster)
			part(groups,"box",c+Vector3(.27,.717,0),Vector3(.32,.065,.58),plaster.darkened(.12))
			for i in range(5):
				part(groups,"box",c+Vector3(.27,.756,-.22+float(i)*.11),Vector3(.29,.016,.024),dark)
			part(groups,"drum",c+Vector3(-.26,.72,.02),Vector3(.055,.012,.055),Color("#3c423c"))
			part(groups,"drum",c+Vector3(-.25,.89,-.35),Vector3(.035,.16,.035),Color("#666b64"))
			part(groups,"box",c+Vector3(-.25,.965,-.29),Vector3(.035,.035,.15),Color("#666b64"))
			part(groups,"box",c+Vector3(.39,.831,.32),Vector3(.29,.022,.31),Color("#6d827a"),.10)
			part(groups,"box",c+Vector3(.41,.73,.421),Vector3(.26,.22,.025),Color("#6d827a"),.04)
			height=.82
		elif record.kind=="wash":
			for side_sign in [-1.0,1.0]: part(groups,"box",c+Vector3(side_sign*0.41,0.35,0),Vector3(0.23,0.70,0.76),concrete)
			part(groups,"box",c+Vector3.UP*0.72,Vector3(1.12,0.15,0.86),concrete.lightened(0.18))
			part(groups,"box",c+Vector3.UP*0.805,Vector3(0.73,0.025,0.51),Color("#655f52"))
			part(groups,"drum",c+Vector3(0.0,0.88,-0.31),Vector3(0.055,0.16,0.055),Color("#5a625f"))
			part(groups,"box",c+Vector3(0,0.96,-0.25),Vector3(0.05,0.05,0.16),Color("#5a625f"))
			height = 0.82
		else:
			# Broken top course on an otherwise solid masonry garden wall.
			for i in range(5):
				var x: float = (float(i)-2.0)*0.42
				if record.site in ["building:-1:0:1","building:-1:0:3"]:
					part(groups,"box",c+Vector3(x,0.11,0),Vector3(0.402,0.22,0.38),concrete.lerp(Color("#8b7962"),float(i%3)*0.17))
					if not worn or i%3!=1:
						part(groups,"box",c+Vector3(x,0.27,0),Vector3(0.392,0.10,0.36),concrete.darkened(0.15),float(i%3-1)*0.02)
						part(groups,"box",c+Vector3(x,0.343,0),Vector3(0.416,0.043,0.38),concrete.lightened(0.06))
				else:
					part(groups,"box",c+Vector3(x,0.115,0),Vector3(0.405,0.23,0.38),concrete)
					if not worn or i%3!=1: part(groups,"box",c+Vector3(x,0.30,0),Vector3(0.405,0.13,0.36),concrete.darkened(0.08))
			height = 0.23 if worn else 0.365
		solid(chunk,rect,origin,base,height)
	var parent := Node3D.new()
	parent.name = "DomesticYards"
	chunk.add_child(parent)
	for kind in groups:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = shared_mesh(kind)
		mm.instance_count = groups[kind].size()
		for i in range(groups[kind].size()):
			mm.set_instance_transform(i,groups[kind][i].transform)
			mm.set_instance_color(i,groups[kind][i].color)
		var batch := MultiMeshInstance3D.new()
		batch.multimesh = mm
		batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(batch)
