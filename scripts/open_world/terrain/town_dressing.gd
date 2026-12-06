extends RefCounted
const Roadside = preload("res://scripts/open_world/generation/roadside_layout.gd")
const SurfaceBatch = preload("res://scripts/open_world/terrain/town_surface_batch.gd")
const Prop = preload("res://scripts/open_world/terrain/roadside_visual.gd")
const Art = preload("res://scripts/open_world/terrain/vegetation_art.gd")
const Scenery = preload("res://scripts/open_world/terrain/scenery_assets.gd")
const Stories = preload("res://scripts/open_world/terrain/evacuation_stories.gd")
const StreetDecay = preload("res://scripts/open_world/terrain/street_decay.gd")
const StreetWear = preload("res://scripts/open_world/terrain/street_wear.gd")
const Grid = preload("res://scripts/open_world/core/chunk_coordinates.gd")
const ResidentialYards = preload("res://scripts/open_world/terrain/residential_yards.gd")
const YardDressing = preload("res://scripts/open_world/terrain/yard_dressing.gd")
const Roads = preload("res://scripts/open_world/generation/road_network.gd")
const Heights = preload("res://scripts/open_world/terrain/height_field.gd")
const MaterialLibrary = preload("res://scripts/open_world/terrain/building_visual.gd")
const HouseModel = preload("res://scripts/open_world/terrain/house_model.gd")
const HouseKitB = preload("res://scripts/open_world/terrain/house_kit_preview.gd")
const TileModel = preload("res://scripts/open_world/terrain/house_tile_variant.gd")
const TwoStorey = preload("res://scripts/open_world/terrain/house_two_storey_preview.gd")
const ReferenceBlock = preload("res://scripts/open_world/terrain/scene15_block.gd")
const Photo = preload("res://scripts/open_world/terrain/photographic_surfaces.gd")
const GrassCoverage = preload("res://scripts/open_world/terrain/grass_coverage.gd")
const PAVING = Color("#9c9788")
const MAX_GRASS: int = 1750
const MAX_SHRUBS: int = 18
const Surfaces = preload("res://scripts/open_world/terrain/surface_library.gd")
static var paving_cache: Dictionary = {}
static var gravel_material: StandardMaterial3D
static var worn_ground_material: ShaderMaterial

static func decorate(chunk: Node3D,cell: Vector2i,data: Dictionary,field: Heights,roads: Roads) -> void:
	# Initial synchronous loading and staged loading use the same ordered work.
	var state:Dictionary={}
	while not decorate_step(chunk,cell,data,field,roads,state):pass

static func decorate_step(chunk: Node3D,cell: Vector2i,data: Dictionary,field: Heights,roads: Roads,state:Dictionary) -> bool:
	var phase:int=int(state.get("phase",0))
	match phase:
		0: decorate_base(chunk,cell,data,field,roads)
		1:
			for area in ResidentialYards.patios(cell,data,roads):
				surface(chunk,field,Vector2(cell)*Grid.CHUNK_SIZE,area,Color("#928a78"),0.058)
		2: ResidentialYards.decorate(chunk,cell,data,field,roads)
		3: StreetWear.decorate(chunk,cell,data,field,roads)
		4: StreetDecay.decorate(chunk,cell,field,roads)
		5: plant_trees(chunk,cell,data,field,roads)
		6: worn_ground(chunk,cell,data,field,roads)
		7: plant_street_props(chunk,cell,data,field,roads)
		8:
			if ReferenceBlock.enabled(cell):
				decorate_courts(chunk,cell,data,field,roads,state)
			else:state["phase"]=12;return false
		9: decorate_walls(chunk,cell,data,field,roads,state)
		10:
			if not state.has("buildings"):
				var children:Array[Node3D]=[]
				for child in chunk.get_children():
					if child.has_meta("building_id"):children.append(child)
				state["buildings"]=children
				state["index"]=0
			var index:int=state.index
			if index<state.buildings.size():
				var child:Node3D=state.buildings[index]
				var lot:Dictionary={}
				for record in data.buildings:
					if record.id==child.get_meta("building_id"):
						lot=record
						break
				if lot.is_empty():
					state["index"]=index+1
					return false
				var step:int=int(state.get("building_step",0))
				var mark:int=Time.get_ticks_usec()
				var label:String=""
				match step:
					0:
						label="reference"
						ReferenceBlock.architecture(child,lot)
					1:
						label="tile_begin"
						state["tile_model"]=TileModel.begin_tile(child,lot,field)
					2:
						var model:Node3D=state.get("tile_model")
						label="tile_%d"%int(model.construct_phase) if is_instance_valid(model) else "tile_skip"
						if is_instance_valid(model) and not model.construct_step():
							state["last_building_job"]=label
							state["last_building_usec"]=Time.get_ticks_usec()-mark
							return false
					3:
						if not state.has("house_state"):
							label="house_begin"
							state["house_state"]=HouseModel.begin_replace(child,lot,field)
							if not state.house_state.is_empty():
								state["last_building_job"]=label
								state["last_building_usec"]=Time.get_ticks_usec()-mark
								return false
						var house_state:Dictionary=state.house_state
						if not house_state.is_empty():
							label="house_phase_%d"%int(house_state.get("phase",-1))
							if int(house_state.get("phase",-1))==4:
								label+="_decay_%d"%int(house_state.decay.decay_phase)
							if not HouseModel.replace_step(child,lot,field,house_state):
								state["last_building_job"]=label
								state["last_building_usec"]=Time.get_ticks_usec()-mark
								return false
							var court_material:ShaderMaterial=state.get("court_material")
							if court_material!=null:HouseModel.apply_court_contacts(court_material,child,lot)
						else:label="house_skip"
						state.erase("house_state")
					4:
						label="two_storey"
						if TwoStorey.enabled and field.world_seed==194 and lot.id==TwoStorey.pick_site(cell,data):
							TwoStorey.mount(child)
					5:
						label="house_kit"
						HouseKitB.mount(child,lot,data.buildings,field,roads)
				state["last_building_job"]=label
				state["last_building_usec"]=Time.get_ticks_usec()-mark
				if step>=5:
					state["index"]=index+1
					state["building_step"]=0
					state.erase("tile_model")
				else:state["building_step"]=step+1
				return false
		11:
			if cell in [Vector2i(-1,0),Vector2i(0,0)]:ReferenceBlock.wire_service(chunk)
			chunk.set_meta("scene15_courts",state.courts)
			chunk.set_meta("scene15_walls",state.walls)
		12:
			Stories.decorate(chunk,cell,data,field,roads)
			SurfaceBatch.prepare(chunk)
			return true
	state["phase"]=phase+1
	return false

static func decorate_base(chunk: Node3D,cell: Vector2i,data: Dictionary,field: Heights,roads: Roads) -> void:
	var origin := Vector2(cell)*Grid.CHUNK_SIZE
	var park: Dictionary = data.plaza
	sidewalk(chunk,field,roads,cell)
	if not park.is_empty():
		var center: Vector2 = park.position
		# Retain a connected worn promenade, with natural ground in the beds.
		for side in [-1.0,1.0]:
			surface(chunk,field,origin,Rect2(center+Vector2(-11,side*6.65-0.60),Vector2(22,1.2)),PAVING)
			surface(chunk,field,origin,Rect2(center+Vector2(side*10.4-0.60,-7.25),Vector2(1.2,14.5)),PAVING)
		surface(chunk,field,origin,Rect2(center-Vector2(11,1.25),Vector2(22,2.5)),PAVING.lightened(0.08),0.075)
		for x_offset in [-7.5,7.5]:
			var tree_at := center+Vector2(x_offset,-4.5)
			var tree := MeshInstance3D.new()
			tree.mesh = Art.mesh_for("tree_alt")
			tree.set_meta("art_tree",true)
			tree.set_meta("near_mesh",tree.mesh)
			tree.set_meta("far_mesh",Art.mesh_for("tree"))
			tree.scale = Vector3.ONE*6.5
			if tree!=null:
				tree.position = local_at(tree_at,field,origin)
				chunk.add_child(tree)
				fixture_collision(chunk,field,origin,tree_at,Vector3(0.55,2.0,0.55),1.0)
			for z_offset in [-2.0,3.5]:
				var bench := center+Vector2(x_offset,z_offset)
				block(chunk,field,origin,bench,Vector3(1.8,0.14,0.46),0.43,Color("#70563c"))
				fixture_collision(chunk,field,origin,bench,Vector3(1.8,0.50,0.46),0.25)
				for leg in [-0.65,0.65]:
					block(chunk,field,origin,bench+Vector2(leg,0),Vector3(0.11,0.44,0.29),0.20,Color("#564d3e"))
		var sign_at := center+Vector2(-4.8,5.5)
		block(chunk,field,origin,sign_at,Vector3(3.8,0.75,0.12),1.24,Color("#445f56"))
		for x_offset in [-1.5,1.5]:
			block(chunk,field,origin,sign_at+Vector2(x_offset,0),Vector3(0.12,1.0,0.11),0.5,Color("#5a5443"))
		var title := Label3D.new()
		title.text = "PARQUE LAS PALMAS"
		title.font_size = 32
		title.pixel_size = 0.007
		title.position = local_at(sign_at+Vector2(0,0.08),field,origin)+Vector3.UP*1.29
		chunk.add_child(title)
	if cell.x==1:
		var street := roads.centerline(1,0,48)
		if cell.y==-1: path(chunk,field,origin,48,-4.52,0.0,2.3)
		if cell.y==0:
			path(chunk,field,origin,48,0.0,street-3.1,2.3)
			path(chunk,field,origin,48,street+3.1,32.0,2.3)
			for stripe in range(5):
				surface(chunk,field,origin,Rect2(Vector2(47.0,street-2.65+float(stripe)*1.25),Vector2(2.0,0.32)),Color("#d0be91"))
		if cell.y==1:
			for descriptor in data.buildings:
				if descriptor.kind=="church":
					var target: Vector2 = descriptor.position+descriptor.facing*float(descriptor.door_depth)
					path(chunk,field,origin,target.x,32.0,target.y,3.1)
	for descriptor in data.buildings:
		if not descriptor.get("scale_v3",false): continue
		if descriptor.kind in ["house","shop"] and cell.y==0:
			var door: Vector2 = descriptor.position+descriptor.facing*float(descriptor.door_depth)
			var curb: float = roads.centerline(1,0,door.x)+signf(door.y-roads.centerline(1,0,door.x))*5.5
			if absf(curb-door.y)>0.35:
				path(chunk,field,origin,door.x,minf(curb,door.y),maxf(curb,door.y),1.15)

static func decorate_courts(chunk: Node3D,cell: Vector2i,data: Dictionary,field: Heights,roads: Roads,state:Dictionary) -> void:
	var origin:=Vector2(cell)*Grid.CHUNK_SIZE
	var courts: Array[Dictionary] = ReferenceBlock.layout(cell,data,roads)
	var court_material:ShaderMaterial
	for court in courts:
		var finish: Material
		if HouseModel.preview_enabled and field.world_seed==194 and court.site==HouseModel.SITE:
			var worn := paving_material(Color("#a59c83"),true).duplicate() as ShaderMaterial
			worn.set_shader_parameter("private_court",true)
			worn.set_shader_parameter("concrete",preload("res://assets/models/house_model/concrete.jpg"))
			worn.set_shader_parameter("court_min",court.rect.position)
			worn.set_shader_parameter("court_max",court.rect.end)
			worn.set_shader_parameter("soil_texture",preload("res://assets/textures/terrain_cc0/ground/albedo.jpg"))
			finish=worn
			court_material=worn
		if TileModel.enabled and field.world_seed==194 and court.site==TileModel.SITE:
			var worn := paving_material(Color("#9b907a"),true).duplicate() as ShaderMaterial
			worn.set_shader_parameter("private_court",true)
			worn.set_shader_parameter("concrete",preload("res://assets/models/house_model/concrete.jpg"))
			worn.set_shader_parameter("court_min",court.rect.position)
			worn.set_shader_parameter("court_max",court.rect.end)
			worn.set_shader_parameter("soil_texture",preload("res://assets/textures/terrain_cc0/ground/albedo.jpg"))
			finish=worn
		surface(chunk,field,origin,court.rect,Color("#a9a38d"),0.10,finish)
	state["courts"]=courts
	state["court_material"]=court_material

static func decorate_walls(chunk: Node3D,cell: Vector2i,data: Dictionary,field: Heights,roads: Roads,state:Dictionary) -> void:
	var origin:=Vector2(cell)*Grid.CHUNK_SIZE
	var walls: Array[Dictionary] = ReferenceBlock.wall_layout(cell,data,roads,chunk.get_meta("art_trees",[]),chunk.get_meta("roadside_props",[]),chunk.get_meta("residential_yards",[]))
	for record in walls: ReferenceBlock.wall(chunk,field,origin,record,HouseModel.preview_enabled and field.world_seed==194 and record.site==HouseModel.SITE,TileModel.enabled and field.world_seed==194 and record.site==TileModel.SITE)
	state["walls"]=walls

## Irregular exposed soil, anchored to existing tree and doorway locations.
## One shared batch per town cell; no additional collision or gameplay state.
static func worn_ground(chunk: Node3D,cell: Vector2i,data: Dictionary,field: Heights,roads: Roads) -> void:
	var marks: Array[Dictionary] = []
	var origin := Vector2(cell)*Grid.CHUNK_SIZE
	for tree in chunk.get_meta("art_trees",[]):
		marks.append({"p":tree.position,"extent":Vector2(1.75,1.40),"yaw":tree.yaw})
	for lot in data.buildings:
		var front: Vector2 = lot.facing
		var half: Vector2 = lot.footprint*0.5
		var depth: float = float(lot.get("door_depth",half.x if absf(front.x)>0.5 else half.y))
		var p: Vector2 = lot.position+front*(depth+1.30)
		if roads.distance_at(p.x,p.y)>7.4 and YardDressing.clear_point(p,cell,[],[],[],1.8):
			marks.append({"p":p,"extent":Vector2(0.62,1.28),"yaw":front.angle()-PI*0.5})
	if marks.is_empty(): return
	if worn_ground_material==null:
		Photo.prepare()
		worn_ground_material = ShaderMaterial.new()
		worn_ground_material.shader = preload("res://shaders/worn_ground.gdshader")
		worn_ground_material.set_shader_parameter("earth",Photo.textures.get("ground_albedo"))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(worn_ground_material)
	for mark in marks:
		var p: Vector2 = mark.p
		var extent: Vector2 = mark.extent
		for i in range(16):
			var a := Vector2.from_angle(float(i)*TAU/16.0)
			var b := Vector2.from_angle(float(i+1)*TAU/16.0)
			for uv in [Vector2.ZERO,a*0.5,b*0.5,a*0.5,a,b,a*0.5,b,b*0.5]:
				var at: Vector2 = p+(uv*extent).rotated(float(mark.yaw))
				st.set_uv(uv)
				st.set_uv2(at/2.0)
				st.set_normal(Vector3.UP)
				st.add_vertex(Vector3(at.x-origin.x,YardDressing.surface_height(field,at)+0.018,at.y-origin.y))
	var node := MeshInstance3D.new()
	node.name = "TrampledSoil"
	node.mesh = st.commit()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	chunk.add_child(node)

## Non-harvestable town trees, with the same physical and navigation bounds.
static func tree_layout(cell: Vector2i,data: Dictionary,roads,seed_value: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not data.plaza.is_empty(): return result
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([cell,seed_value,0xA05])
	var origin := Vector2(cell)*Grid.CHUNK_SIZE
	var paved: Array[Rect2] = ResidentialYards.patios(cell,data,roads)
	for record in ResidentialYards.layout(cell,data,roads,seed_value): paved.append(record.rect)
	for court in ReferenceBlock.layout(cell,data,roads): paved.append(court.rect)
	for i in range(48):
		if result.size()>=6: break
		var p: Vector2 = origin+Vector2(rng.randf_range(3.0,29.0),rng.randf_range(3.0,29.0))
		if roads.distance_at(p.x,p.y)<6.5 or not YardDressing.clear_point(p,cell,data.buildings,[],[],2.1): continue
		if cell.x==1 and absf(p.x-48.0)<3.3: continue
		var safe: bool = true
		for area in paved:
			if area.grow(1.8).has_point(p): safe = false
		for other in result:
			if p.distance_to(other.position)<6.0: safe = false
		if safe: result.append({"position":p,"height":rng.randf_range(4.1,6.0),"yaw":rng.randf_range(0,TAU),"kind":"tree" if i%2==0 else "tree_alt"})
	return result

static func plant_trees(chunk: Node3D,cell: Vector2i,data: Dictionary,field: Heights,roads: Roads) -> void:
	var records: Array[Dictionary] = tree_layout(cell,data,roads,field.world_seed)
	chunk.set_meta("art_trees",records)
	var origin := Vector2(cell)*Grid.CHUNK_SIZE
	for record in records:
		var node := MeshInstance3D.new()
		var species: String = "caribbean_palm" if posmod(hash(record.position),5)==0 else record.kind
		node.mesh = Art.mesh_for(species)
		node.set_meta("near_mesh",node.mesh)
		node.set_meta("far_mesh",node.mesh)
		node.set_meta("botanical_species",species)
		node.position = local_at(record.position,field,origin)
		node.scale = Vector3.ONE*record.height
		node.rotation.y = record.yaw
		node.set_meta("art_tree",true)
		chunk.add_child(node)
		fixture_collision(chunk,field,origin,record.position,Vector3(record.height*0.10,2.0,record.height*0.10),1.0)

## Compose recognizable streets using the existing vehicle and fixture meshes.
## These are wrecks/fixtures, not drivable cars or resource generators.
static func street_props(cell: Vector2i,data: Dictionary,roads,seed_value: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not data.plaza.is_empty(): return result
	var generator := Roadside.new(seed_value)
	var trees: Array[Dictionary] = tree_layout(cell,data,roads,seed_value)
	var reserved: Array[Rect2] = ResidentialYards.patios(cell,data,roads)
	for r in ResidentialYards.layout(cell,data,roads,seed_value): reserved.append(r.rect)
	var origin := Vector2(cell)*Grid.CHUNK_SIZE
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value,cell,0xA051])
	for route in roads.describe(cell).routes:
		var axis: int = route.axis
		var corridor: int = floori(float(cell.x if axis==0 else cell.y)/4.0)
		for kind in ["pickup" if rng.randf()<0.6 else "sports","pole","fence","dumpster" if posmod(hash(cell),3)==0 else "barrel","sign"]:
			if result.size()>=5: break
			var placed: bool = false
			for slot in range(8):
				var along: float = (origin.y if axis==0 else origin.x)+4.0+float(slot%4)*7.5
				var side: float = -1.0 if (slot+posmod(hash([cell,kind]),2))%2==0 else 1.0
				var offset: float = 7.40
				if kind in ["pole","sign"]: offset = 6.35
				var cross: float = roads.centerline(axis,corridor,along)+side*offset
				var p := Vector2(cross,along) if axis==0 else Vector2(along,cross)
				var distance: Vector2 = roads.distances_at(p.x,p.y)
				if maxf(distance.x,distance.y)<10.0 or (cell.x==1 and absf(p.x-48.0)<4.0): continue
				var candidates: Array[Dictionary] = []
				generator.add_candidate(candidates,cell,kind,p,1-axis if kind=="fence" else axis,data.buildings,trees)
				if candidates.is_empty(): continue
				var r: Dictionary = candidates[0]
				var safe: bool = true
				for area in reserved:
					if r.rect.grow(0.6).intersects(area): safe = false
				for other in result:
					if r.rect.grow(0.8).intersects(other.rect): safe = false
				for corner in [r.rect.position,r.rect.end,Vector2(r.rect.position.x,r.rect.end.y),Vector2(r.rect.end.x,r.rect.position.y)]:
					if roads.distance_at(corner.x,corner.y)<5.96 or not YardDressing.clear_point(corner,cell,data.buildings,trees,[],0.65): safe = false
				if safe:
					result.append(r)
					placed = true
					break
			if placed: continue
	return result

static func plant_street_props(chunk: Node3D,cell: Vector2i,data: Dictionary,field: Heights,roads: Roads) -> void:
	var records: Array[Dictionary] = street_props(cell,data,roads,field.world_seed)
	chunk.set_meta("roadside_props",records)
	for record in records:
		if record.kind in ["pickup","sports","truck","dumpster","barrel"]:
			# Grounded service/parking apron, no extra collider.
			surface(chunk,field,Vector2(cell)*Grid.CHUNK_SIZE,record.rect.grow(0.12),Color("#77766b"),0.035)
			chunk.set_meta("service_aprons",int(chunk.get_meta("service_aprons",0))+1)
		var prop := Prop.new()
		chunk.add_child(prop)
		prop.setup(cell,record)
	place_abandoned_clutter(chunk,cell,data,field,roads,records)

## Small authored debris piles beyond the parking apron, clear of doors and roads.
static func place_abandoned_clutter(chunk: Node3D,cell: Vector2i,data: Dictionary,field: Heights,roads: Roads,records: Array[Dictionary]) -> void:
	var trees: Array[Dictionary] = tree_layout(cell,data,roads,field.world_seed)
	var placed: Array[Vector2] = []
	for record in records:
		if not record.kind in ["pickup","sports","truck","dumpster","barrel"]: continue
		var count: int = 0
		var area: Rect2 = record.rect.grow(0.8)
		for p in [area.position,area.end,Vector2(area.position.x,area.end.y),Vector2(area.end.x,area.position.y)]:
			if count>=2 or placed.size()>=10: break
			if roads.distance_at(p.x,p.y)<6.5 or not YardDressing.clear_point(p,cell,data.buildings,trees,records,0.45): continue
			if cell.x==1 and absf(p.x-48.0)<2.1: continue
			var clear: bool = true
			for other in placed:
				if p.distance_to(other)<0.8: clear = false
			for patio in ResidentialYards.patios(cell,data,roads):
				if patio.grow(0.45).has_point(p): clear = false
			if not clear: continue
			var node := Scenery.fit("trash" if count==0 else "pallet",Vector3(0.68,0.43,0.60) if count==0 else Vector3(0.82,0.18,0.62))
			if node==null: continue
			node.position = local_at(p,field,Vector2(cell)*Grid.CHUNK_SIZE)
			node.rotation.y = float(posmod(hash(p),628))*0.01
			node.name = "AbandonedClutter"+str(placed.size())
			chunk.add_child(node)
			placed.append(p)
			count += 1
	chunk.set_meta("scene11_clutter",placed)

static func paving_material(tint: Color,pilot: bool=false) -> Material:
	var key: Array = [tint,pilot]
	if paving_cache.has(key): return paving_cache[key]
	var concrete: Texture2D = Photo.architecture_texture("plaster_worn","albedo")
	if concrete==null: return MaterialLibrary.material_for(tint)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/town_pavement.gdshader")
	mat.set_shader_parameter("tint",tint)
	mat.set_shader_parameter("concrete",concrete)
	mat.set_shader_parameter("wear_map",Surfaces.tile("asphalt"))
	mat.set_shader_parameter("tropical_pilot",pilot)
	paving_cache[key] = mat
	return mat

## Low, non-solid regrowth. Keep access lanes, the pavement and every existing
## fixture clear. Records are fixed by seed and independent of the player.
static func cover_layout(cell: Vector2i,data: Dictionary,field: Heights,roads: Roads,seed_value: int) -> Dictionary:
	var result: Dictionary = {"grass":[],"shrubs":[],"flowers":[]}
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value,cell,0x1905])
	var origin := Vector2(cell)*Grid.CHUNK_SIZE
	var patches := GrassCoverage.field(seed_value)
	var park: Dictionary = data.plaza
	var paved: Array[Rect2] = ResidentialYards.patios(cell,data,roads)
	for record in ResidentialYards.layout(cell,data,roads,seed_value): paved.append(record.rect)
	var street_records: Array[Dictionary] = street_props(cell,data,roads,seed_value)
	for record in street_records: paved.append(record.rect)
	var trees_for_grass: Array[Dictionary] = tree_layout(cell,data,roads,seed_value)
	for court in ReferenceBlock.layout(cell,data,roads): paved.append(court.rect)
	for i in range(576):
		var p: Vector2 = origin+Vector2((float(i%24)+rng.randf_range(0.15,0.85))*32.0/24.0,(float(i/24)+rng.randf_range(0.15,0.85))*32.0/24.0)
		if roads.distance_at(p.x,p.y)<6.5 or not YardDressing.clear_point(p,cell,data.buildings,[],[],0.8): continue
		if cell.x==1 and absf(p.x-48.0)<2.1: continue
		var occupied: bool = false
		for area in paved:
			if area.grow(0.18).has_point(p): occupied = true
		if occupied: continue
		var in_bed: bool = false
		if not park.is_empty():
			var relative: Vector2 = p-park.position
			if absf(relative.x)<11.6 and absf(relative.y)<8.0:
				if absf(relative.y)<1.85 or absf(relative.y)>5.7 or absf(relative.x)>9.4: continue
				if absf(absf(relative.x)-7.5)<1.35 or relative.distance_to(Vector2(-4.8,5.5))<2.1: continue
				in_bed = true
		var cluster: float = smoothstep(-0.43,0.35,patches.get_noise_2d(p.x,p.y))
		if not in_bed and rng.randf()>lerpf(0.18,0.96,cluster): continue
		var record: Dictionary = {"position":p,"ground":YardDressing.surface_height(field,p),"scale":rng.randf_range(0.42,1.35),"angle":rng.randf_range(0.0,TAU),"color":Color("#647641").lerp(Color("#b4a270"),rng.randf())}
		var clustered: bool = false
		for tree in trees_for_grass:
			var tree_dist: float = p.distance_squared_to(tree.position)
			if tree_dist<1.35*1.35: occupied = true
			if tree_dist<3.7*3.7: clustered = true
		for building in data.buildings:
			var q: Vector2 = ((p-building.position).abs()-building.footprint*0.5).max(Vector2.ZERO)
			if q.length_squared()<2.0*2.0: clustered = true
		if not occupied and result.shrubs.size()<MAX_SHRUBS and rng.randf()<(0.30 if in_bed else (0.23 if clustered else 0.015)):
			var shrub: Dictionary = record.duplicate()
			shrub.scale = rng.randf_range(0.65,1.25)
			result.shrubs.append(shrub)
	if cell in [Vector2i(-1,0),Vector2i(0,0)]:
		var grouped: Array[Dictionary] = []
		for lot in data.buildings:
			if not lot.id in ["building:-1:0:1","building:-1:0:3","building:0:0:0"]: continue
			var half: Vector2=lot.footprint*0.5
			for side in [-1.0,1.0]:
				for j in range(4):
					var p: Vector2=lot.position+Vector2(side*(half.x+1.05+0.20*sin(j*2.3)),half.y*0.36+j*0.67)
					if roads.distance_at(p.x,p.y)<6.5 or not YardDressing.clear_point(p,cell,data.buildings,trees_for_grass,street_records,0.82): continue
					var clear: bool=true
					for area in paved:
						if area.grow(0.64).has_point(p): clear=false
					if not clear: continue
					grouped.append({"position":p,"ground":YardDressing.surface_height(field,p),"scale":1.12+0.30*sin(float(j)*1.8+side),"angle":float(j)*2.4,"color":Color("#758351"),"pilot_banana":j%2==0})
		for record in result.shrubs:
			if grouped.size()>=MAX_SHRUBS: break
			var clear: bool=true
			for prior in grouped:
				if record.position.distance_to(prior.position)<1.2: clear=false
			if clear: grouped.append(record)
		result.shrubs=grouped
	# Fine grass is a low continuous layer, not oversized isolated shrubs.
	# Scatter deterministic candidates without a recognizable lattice.
	# The independent RNG preserves existing shrub positions.
	var grass_blockers: Array[Rect2] = []
	for area in paved: grass_blockers.append(area.grow(0.58))
	var grass_rng := RandomNumberGenerator.new()
	grass_rng.seed = hash([seed_value,cell,0x6a25])
	for i in range(4096):
		if result.grass.size()>=MAX_GRASS-64: break
		var p: Vector2 = origin+Vector2(grass_rng.randf(),grass_rng.randf())*32.0
		var d: Vector2 = roads.distances_at(p.x,p.y)
		# Sidewalks end before intersections: fill the exposed corners, not traffic lanes.
		var corner: bool = minf(d.x,d.y)>=4.05 and maxf(d.x,d.y)<=5.25
		if (minf(d.x,d.y)<6.5 and not corner) or not YardDressing.clear_point(p,cell,data.buildings,[],[],0.8): continue
		if cell.x==1 and absf(p.x-48.0)<2.1: continue
		var occupied: bool = false
		for area in grass_blockers:
			if area.has_point(p):
				occupied = true
				break
		if occupied: continue
		if not park.is_empty():
			var relative: Vector2 = p-park.position
			if absf(relative.x)<11.6 and absf(relative.y)<8.0:
				if absf(relative.y)<2.15 or absf(relative.y)>5.35 or absf(relative.x)>9.05: continue
				if absf(absf(relative.x)-7.5)<1.65 or relative.distance_to(Vector2(-4.8,5.5))<2.4: continue
		var cluster: float = GrassCoverage.sample(patches,p.x,p.y)
		var tree_clearance_squared: float = INF
		for tree in trees_for_grass: tree_clearance_squared = minf(tree_clearance_squared,p.distance_squared_to(tree.position))
		var tree_clearance: float = sqrt(tree_clearance_squared)
		if tree_clearance<0.95: continue
		var edge_squared: float = INF
		for building in data.buildings:
			var q: Vector2 = ((p-building.position).abs()-building.footprint*0.5).max(Vector2.ZERO)
			edge_squared = minf(edge_squared,q.length_squared())
		for area in paved:
			var q: Vector2 = ((p-area.get_center()).abs()-area.size*0.5).max(Vector2.ZERO)
			edge_squared = minf(edge_squared,q.length_squared())
		var worn: float = smoothstep(0.95,2.2,tree_clearance)
		if grass_rng.randf()>lerpf(0.52,0.98,cluster)*worn: continue
		var species: int = 0 if corner or tree_clearance<2.3 else (2 if edge_squared<2.89 and grass_rng.randf()<0.72 else (1 if grass_rng.randf()<0.52 else 0))
		var tint: Color = Color("#849064").lerp(Color("#b5a380"),clampf(1.0-cluster+grass_rng.randf_range(-0.22,0.22),0.0,1.0))
		result.grass.append({"position":p,"ground":YardDressing.surface_height(field,p),"scale":grass_rng.randf_range(0.72,1.10) if not corner else 0.72,"angle":grass_rng.randf_range(0.0,TAU),"color":tint,"corner":corner,"species":species,"variation":grass_rng.randf(),"height_scale":grass_rng.randf_range(0.7,1.1)*[0.53,1.0,1.78][species]})
	# A sparse belt of mature seed grass at the ends of actual fences.
	# Use the same placement bounds, never add collision or alter the fence.
	for prop in street_records:
		if prop.kind!="fence": continue
		var rect: Rect2 = prop.rect
		for i in range(18):
			if result.grass.size()>=MAX_GRASS-32: break
			var side: float = -1.0 if i%2==0 else 1.0
			var along: float = grass_rng.randf_range(-0.85,0.85)
			var p: Vector2 = rect.get_center()+Vector2(along*(rect.size.x*0.5+0.25),side*(rect.size.y*0.5+0.62)) if rect.size.x>=rect.size.y else rect.get_center()+Vector2(side*(rect.size.x*0.5+0.62),along*(rect.size.y*0.5+0.25))
			var d: Vector2 = roads.distances_at(p.x,p.y)
			var corner: bool = minf(d.x,d.y)>=4.05 and maxf(d.x,d.y)<=5.25
			if (minf(d.x,d.y)<6.5 and not corner) or not YardDressing.clear_point(p,cell,data.buildings,trees_for_grass,[],0.8): continue
			if cell.x==1 and absf(p.x-48.0)<2.1: continue
			var clear: bool = true
			for area in grass_blockers:
				if area.has_point(p): clear=false; break
			if not clear: continue
			if not park.is_empty() and Rect2(park.position-Vector2(11.6,8),Vector2(23.2,16)).has_point(p): continue
			result.grass.append({"position":p,"ground":YardDressing.surface_height(field,p),"scale":0.78,"angle":grass_rng.randf_range(0,TAU),"color":Color("#a0976a"),"corner":corner,"species":2,"variation":grass_rng.randf(),"height_scale":grass_rng.randf_range(1.4,1.8)})
	# Narrow, low regrowth at the outer gravel edge. Never in a traffic lane,
	# on a crossing or in the wider sidewalk band.
	for route in roads.describe(cell).routes:
		var axis: int = route.axis
		var corridor: int = floori(float(cell.x if axis==0 else cell.y)/4.0)
		for i in range(28):
			if result.grass.size()>=MAX_GRASS: break
			var along: float = (origin.y if axis==0 else origin.x)+1.2+float(posmod(i*9,28))*1.05+rng.randf_range(-0.22,0.22)
			if patches.get_noise_2d(along,axis*17.0)<-0.25: continue
			for side in [-1.0,1.0]:
				if result.grass.size()>=MAX_GRASS: break
				var across: float = roads.centerline(axis,corridor,along)+side*rng.randf_range(4.08,4.30)
				var p := Vector2(across,along) if axis==0 else Vector2(along,across)
				var distances: Vector2 = roads.distances_at(p.x,p.y)
				if minf(distances.x,distances.y)<4.0 or maxf(distances.x,distances.y)<8.0: continue
				if cell.x==1 and absf(p.x-48.0)<2.1: continue
				if not YardDressing.clear_point(p,cell,data.buildings,[],[],0.8): continue
				var clear: bool = true
				for area in paved:
					if area.grow(0.20).has_point(p): clear = false
				if not clear: continue
				result.grass.append({"position":p,"ground":YardDressing.surface_height(field,p),"scale":rng.randf_range(0.24,0.40),"angle":rng.randf_range(0,TAU),"color":Color("#667849").lerp(Color("#ad9860"),rng.randf()),"roadside":true})
	for i in range(0,result.grass.size(),60):
		var record: Dictionary = result.grass[i]
		var p: Vector2 = record.position
		var dx: float = (YardDressing.surface_height(field,p+Vector2(0.18,0))-YardDressing.surface_height(field,p-Vector2(0.18,0)))/0.36
		var dz: float = (YardDressing.surface_height(field,p+Vector2(0,0.18))-YardDressing.surface_height(field,p-Vector2(0,0.18)))/0.36
		record["litter_normal"] = Vector3(-dx,1.0,-dz).normalized()
	return result

## Walkways follow both road corridors, with segmented concrete edging.
## The 12 cm curb is cosmetic and leaves the existing crossings open.
static func sidewalk(chunk: Node3D,field: Heights,roads: Roads,cell: Vector2i) -> void:
	var origin := Vector2(cell)*Grid.CHUNK_SIZE
	var segments: Array[Dictionary] = []
	for route in roads.describe(cell).routes:
		var axis: int = route.axis
		var corridor: int = floori(float(cell.x if axis==0 else cell.y)/4.0)
		for side in [-1.0,1.0]:
			for i in range(16):
				var a: float = (origin.y if axis==0 else origin.x)+float(i)*2.0
				var b: float = a+2.0
				var points: Array[Vector2] = []
				for along in [a,b]:
					for offset in [4.48,5.92]:
						var across: float = roads.centerline(axis,corridor,along)+side*offset
						points.append(Vector2(across,along) if axis==0 else Vector2(along,across))
				var clear: bool = true
				for point in points:
					var d: Vector2 = roads.distances_at(point.x,point.y)
					if (d.y if axis==0 else d.x)<6.2: clear = false
					if not Rect2(origin,Vector2.ONE*Grid.CHUNK_SIZE).grow(0.01).has_point(point): clear = false
				if clear: segments.append({"points":points,"curb":not (axis==1 and cell.x==1 and a<49.5 and b>46.5)})
	if segments.is_empty(): return
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES,paving_material(Color("#a8a18b"),cell in [Vector2i(-1,0),Vector2i(0,0)]))
	for segment in segments:
		var p: Array = segment.points
		paving_quad(mesh,field,origin,[p[0],p[2],p[1],p[3]],0.082)
	mesh.surface_end()
	add_surface(chunk,mesh)
	# Drainage and compacted grit between asphalt and sidewalk. A second
	# shared mesh stays on the ground and does not modify road physics.
	if gravel_material==null:
		gravel_material = StandardMaterial3D.new()
		Photo.prepare()
		# soil_detail is packed data, not an albedo; do not display its green channel.
		gravel_material.albedo_color = Color("#aaa18d")
		gravel_material.albedo_texture = Photo.textures.get("ground_albedo")
		gravel_material.uv1_scale = Vector3(0.65,0.65,1.0)
		gravel_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		gravel_material.roughness = 0.96
	var gutter := ImmediateMesh.new()
	gutter.surface_begin(Mesh.PRIMITIVE_TRIANGLES,Photo.architecture("plaster_worn",Color("#79786b"),1.6) if cell in [Vector2i(-1,0),Vector2i(0,0)] else gravel_material)
	for segment in segments:
		var p: Array = segment.points
		var a: Vector2 = p[0]
		var b: Vector2 = p[2]
		var u: Vector2 = (p[1]-a).normalized()
		var v: Vector2 = (p[3]-b).normalized()
		paving_quad(gutter,field,origin,[a-u*0.70,b-v*0.70,a,b],0.022)
	gutter.surface_end()
	add_surface(chunk,gutter)
	var curb := ImmediateMesh.new()
	curb.surface_begin(Mesh.PRIMITIVE_TRIANGLES,MaterialLibrary.material_for(Color("#9a9686")))
	var count: int = 0
	for segment in segments:
		if not segment.curb: continue
		var p: Array = segment.points
		var wear: float = float(posmod(hash([field.world_seed,p[0],0x24]),100))/100.0
		var inset: float = 0.10 if wear>0.83 else 0.012
		var top: float = 0.090 if wear>0.83 else 0.12
		var a: Vector2 = p[0].lerp(p[2],inset)
		var b: Vector2 = p[2].lerp(p[0],inset)
		var u: Vector2 = (p[1]-p[0]).normalized()
		var v: Vector2 = (p[3]-p[2]).normalized()
		paving_quad(curb,field,origin,[a,a+u*0.18,b,b+v*0.18],top)
		var normal := -Vector3(u.x,0,u.y)
		var face: Array[Vector3] = [paving_at(a,field,origin,0.012),paving_at(b,field,origin,0.012),paving_at(a,field,origin,top),paving_at(b,field,origin,top)]
		var order: Array = [0,1,2,1,3,2] if (face[1]-face[0]).cross(face[2]-face[0]).dot(normal)<0 else [0,2,1,1,2,3]
		for j in order:
			curb.surface_set_normal(normal)
			curb.surface_add_vertex(face[j])
		count += 1
	if count>0:
		curb.surface_end()
		var node := MeshInstance3D.new()
		node.name = "MunicipalCurb"
		node.mesh = curb
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		chunk.add_child(node)
	chunk.set_meta("municipal_paving_segments",segments.size())

static func paving_quad(mesh: ImmediateMesh,field: Heights,origin: Vector2,p: Array[Vector2],lift: float) -> void:
	var order: Array = [0,1,2,1,3,2] if (p[1]-p[0]).cross(p[2]-p[0])>0 else [0,2,1,1,2,3]
	for i in order:
		mesh.surface_set_normal(Vector3.UP)
		mesh.surface_set_uv(p[i])
		mesh.surface_add_vertex(paving_at(p[i],field,origin,lift))

static func path(chunk: Node3D,field: Heights,origin: Vector2,x: float,start: float,end: float,width: float) -> void:
	if end<=start: return
	surface(chunk,field,origin,Rect2(Vector2(x-width*0.5,start),Vector2(width,end-start)),PAVING)

static func surface(chunk: Node3D,field: Heights,origin: Vector2,area: Rect2,tint: Color,lift: float = 0.055,finish: Material = null) -> void:
	# Only anonymous, immutable public ground surfaces; authored private
	# courts keep their original ImmediateMesh, contact uniforms and edges.
	if finish==null:
		var mat:Material=MaterialLibrary.material_for(tint) if tint==Color("#d0be91") else paving_material(tint,Vector2i(origin/32.0) in [Vector2i(-1,0),Vector2i(0,0)])
		var vertices:=PackedVector3Array()
		var uv:=PackedVector2Array()
		var columns:=maxi(1,ceili(area.size.x/2.0))
		var rows:=maxi(1,ceili(area.size.y/2.0))
		var stride:=area.size/Vector2(columns,rows)
		for x in range(columns):
			for z in range(rows):
				var at:=area.position+Vector2(x,z)*stride
				var a:=paving_at(at,field,origin,lift)
				var b:=paving_at(at+Vector2(stride.x,0),field,origin,lift)
				var c:=paving_at(at+Vector2(0,stride.y),field,origin,lift)
				var d:=paving_at(at+stride,field,origin,lift)
				for point in [a,b,c,b,d,c]:
					vertices.append(point)
					uv.append(Vector2(point.x,point.z)+origin)
		SurfaceBatch.add_source(chunk,mat,vertices,uv)
		return
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES,finish if finish!=null else (MaterialLibrary.material_for(tint) if tint==Color("#d0be91") else paving_material(tint,Vector2i(origin/32.0) in [Vector2i(-1,0),Vector2i(0,0)])))
	var private_court:bool=finish is ShaderMaterial and bool(finish.get_shader_parameter("private_court"))
	var step:float=.42 if private_court else 2.0
	var columns := maxi(1,ceili(area.size.x/step))
	var rows := maxi(1,ceili(area.size.y/step))
	var stride := area.size/Vector2(columns,rows)
	for x in range(columns):
		for z in range(rows):
			var p := area.position+Vector2(x,z)*stride
			var a := private_court_at(p,area,field,origin,lift) if private_court else paving_at(p,field,origin,lift)
			var b := private_court_at(p+Vector2(stride.x,0),area,field,origin,lift) if private_court else paving_at(p+Vector2(stride.x,0),field,origin,lift)
			var c := private_court_at(p+Vector2(0,stride.y),area,field,origin,lift) if private_court else paving_at(p+Vector2(0,stride.y),field,origin,lift)
			var d := private_court_at(p+stride,area,field,origin,lift) if private_court else paving_at(p+stride,field,origin,lift)
			for point in [a,b,c,b,d,c]:
				mesh.surface_set_normal(Vector3.UP)
				mesh.surface_set_uv(Vector2(point.x,point.z)+origin)
				mesh.surface_add_vertex(point)
			if private_court:
				# Actual slab thickness at the two eroded outer edges. The
				# sidewalk connection and original entrance stay intact.
				if x==columns-1:private_court_edge(mesh,b,d,field,origin,Vector3.RIGHT)
				if z==rows-1:private_court_edge(mesh,d,c,field,origin,Vector3.BACK)
	mesh.surface_end()
	add_surface(chunk,mesh)

static func private_court_at(p:Vector2,area:Rect2,field:Heights,origin:Vector2,lift:float) -> Vector3:
	var q:=p
	if absf(p.x-area.end.x)<.002:
		q.x-=.04+.04*(1.0+sin((p.y-area.position.y)*5.3))
	if absf(p.y-area.end.y)<.002:
		q.y-=.04+.05*(1.0+sin((p.x-area.position.x)*7.2))
	return paving_at(q,field,origin,lift)

static func private_court_edge(mesh:ImmediateMesh,a:Vector3,b:Vector3,field:Heights,origin:Vector2,normal:Vector3) -> void:
	var p:=Vector2(a.x,a.z)+origin
	var q:=Vector2(b.x,b.z)+origin
	var low_a:=paving_at(p,field,origin,.005)
	var low_b:=paving_at(q,field,origin,.005)
	for point in [a,low_a,b,b,low_a,low_b]:
		mesh.surface_set_normal(normal)
		mesh.surface_set_uv(Vector2(point.x,point.z)+origin)
		mesh.surface_add_vertex(point)

static func paving_at(p: Vector2,field: Heights,origin: Vector2,lift: float) -> Vector3:
	return Vector3(p.x-origin.x,YardDressing.surface_height(field,p)+lift,p.y-origin.y)

static func add_surface(chunk: Node3D,mesh: ImmediateMesh) -> void:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	chunk.add_child(node)

static func fixture_collision(chunk: Node3D,field: Heights,origin: Vector2,at: Vector2,size: Vector3,height: float) -> void:
	var body := StaticBody3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	body.position = local_at(at,field,origin)+Vector3.UP*height
	chunk.add_child(body)
	var rects: Array = chunk.get_meta("town_solids",[])
	var extent := Vector2(size.x,size.z)
	rects.append(Rect2(at-extent*0.5,extent))
	chunk.set_meta("town_solids",rects)

static func local_at(at: Vector2,field: Heights,origin: Vector2) -> Vector3:
	return Vector3(at.x-origin.x,field.height_at(at.x,at.y),at.y-origin.y)

static func block(parent: Node3D,field: Heights,origin: Vector2,at: Vector2,size: Vector3,height: float,tint: Color,yaw: float = 0.0) -> void:
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	node.mesh = mesh
	node.material_override = MaterialLibrary.material_for(tint)
	node.position = local_at(at,field,origin)+Vector3.UP*height
	node.rotation.y = yaw
	parent.add_child(node)
