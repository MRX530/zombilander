extends RefCounted
const Grid = preload("res://scripts/open_world/core/chunk_coordinates.gd")
const YardDressing = preload("res://scripts/open_world/terrain/yard_dressing.gd")
const Roads = preload("res://scripts/open_world/generation/road_network.gd")
const Heights = preload("res://scripts/open_world/terrain/height_field.gd")
const Nature = preload("res://scripts/open_world/terrain/scenery_assets.gd")
const MaterialLibrary = preload("res://scripts/open_world/terrain/building_visual.gd")
const Photo = preload("res://scripts/open_world/terrain/photographic_surfaces.gd")
const PAVING = Color("#9c9788")
const MAX_GRASS: int = 84
const MAX_SHRUBS: int = 8
const Surfaces = preload("res://scripts/open_world/terrain/surface_library.gd")
static var paving_cache: Dictionary = {}

static func decorate(chunk: Node3D,cell: Vector2i,data: Dictionary,field: Heights,roads: Roads) -> void:
	var origin := Vector2(cell)*Grid.CHUNK_SIZE
	var park: Dictionary = data.plaza
	if cell.y==0: sidewalk(chunk,field,roads,origin)
	if not park.is_empty():
		var center: Vector2 = park.position
		# Retain a connected worn promenade, with natural ground in the beds.
		for side in [-1.0,1.0]:
			surface(chunk,field,origin,Rect2(center+Vector2(-11,side*6.65-0.60),Vector2(22,1.2)),PAVING)
			surface(chunk,field,origin,Rect2(center+Vector2(side*10.4-0.60,-7.25),Vector2(1.2,14.5)),PAVING)
		surface(chunk,field,origin,Rect2(center-Vector2(11,1.25),Vector2(22,2.5)),PAVING.lightened(0.08),0.075)
		for x_offset in [-7.5,7.5]:
			var tree_at := center+Vector2(x_offset,-4.5)
			var tree := Nature.fit("tree",Vector3(4.5,6.5,4.5))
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
		if descriptor.kind=="house":
			var back: Vector2 = descriptor.yard
			if back.is_finite(): yard(chunk,field,origin,back,descriptor.facing)
		if descriptor.kind in ["shop","church"]:
			var front: Vector2 = descriptor.facing
			var ground_position: Vector2 = descriptor.position+front*(float(descriptor.door_depth)+0.08)
			var sign := Label3D.new()
			sign.text = "COLMADO LAS PALMAS" if descriptor.kind=="shop" else "IGLESIA LAS PALMAS"
			sign.font_size = 36
			sign.pixel_size = 0.009
			sign.position = Vector3(ground_position.x-origin.x,float(descriptor.floor_y)+2.80,ground_position.y-origin.y)
			sign.rotation.y = descriptor.yaw
			chunk.add_child(sign)

static func paving_material(tint: Color) -> Material:
	if paving_cache.has(tint): return paving_cache[tint]
	var concrete: Texture2D = Photo.architecture_texture("plaster_worn","albedo")
	if concrete==null: return MaterialLibrary.material_for(tint)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/town_pavement.gdshader")
	mat.set_shader_parameter("tint",tint)
	mat.set_shader_parameter("concrete",concrete)
	mat.set_shader_parameter("wear_map",Surfaces.tile("asphalt"))
	paving_cache[tint] = mat
	return mat

## Low, non-solid regrowth. Keep access lanes, the pavement and every existing
## fixture clear. Records are fixed by seed and independent of the player.
static func cover_layout(cell: Vector2i,data: Dictionary,field: Heights,roads: Roads,seed_value: int) -> Dictionary:
	var result: Dictionary = {"grass":[],"shrubs":[],"flowers":[]}
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value,cell,0x1905])
	var origin := Vector2(cell)*Grid.CHUNK_SIZE
	var park: Dictionary = data.plaza
	for i in range(196):
		var p: Vector2 = origin+Vector2((float(i%14)+rng.randf_range(0.15,0.85))*32.0/14.0,(float(i/14)+rng.randf_range(0.15,0.85))*32.0/14.0)
		if roads.distance_at(p.x,p.y)<6.5 or not YardDressing.clear_point(p,cell,data.buildings,[],[],0.8): continue
		if cell.x==1 and absf(p.x-48.0)<2.1: continue
		var in_bed: bool = false
		if not park.is_empty():
			var relative: Vector2 = p-park.position
			if absf(relative.x)<11.6 and absf(relative.y)<8.0:
				if absf(relative.y)<1.85 or absf(relative.y)>5.7 or absf(relative.x)>9.4: continue
				if absf(absf(relative.x)-7.5)<1.35 or relative.distance_to(Vector2(-4.8,5.5))<2.1: continue
				in_bed = true
		var cluster: float = sin(p.x*0.39)*cos(p.y*0.31)
		if not in_bed and cluster<0.05 and rng.randf()<0.75: continue
		var record: Dictionary = {"position":p,"ground":YardDressing.surface_height(field,p),"scale":rng.randf_range(0.75,1.35),"angle":rng.randf_range(0.0,TAU),"color":Color("#83906b")}
		if result.grass.size()<MAX_GRASS: result.grass.append(record)
		if in_bed and result.shrubs.size()<MAX_SHRUBS and rng.randf()<0.30:
			var shrub: Dictionary = record.duplicate()
			shrub.scale = 0.65
			result.shrubs.append(shrub)
	return result

static func sidewalk(chunk: Node3D,field: Heights,roads: Roads,origin: Vector2) -> void:
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES,paving_material(Color("#a8a18b")))
	for offset in [-5.35,5.35]:
		for i in range(16):
			var x0 := origin.x+float(i)*2.0
			var x1 := x0+2.0
			var y0: float = roads.centerline(1,0,x0)+offset
			var y1: float = roads.centerline(1,0,x1)+offset
			if minf(absf(roads.centerline(0,0,y0)-x0),absf(roads.centerline(0,0,y1)-x1))<5.6: continue
			var vertices: Array[Vector2] = [Vector2(x0,y0-0.56),Vector2(x1,y1-0.56),Vector2(x0,y0+0.56),Vector2(x1,y1+0.56)]
			for vertex in [0,1,2,1,3,2]:
				mesh.surface_set_normal(Vector3.UP)
				mesh.surface_set_uv(vertices[vertex])
				mesh.surface_add_vertex(paving_at(vertices[vertex],field,origin,0.082))
	mesh.surface_end()
	add_surface(chunk,mesh)

static func path(chunk: Node3D,field: Heights,origin: Vector2,x: float,start: float,end: float,width: float) -> void:
	if end<=start: return
	surface(chunk,field,origin,Rect2(Vector2(x-width*0.5,start),Vector2(width,end-start)),PAVING)

static func surface(chunk: Node3D,field: Heights,origin: Vector2,area: Rect2,tint: Color,lift: float = 0.055) -> void:
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES,MaterialLibrary.material_for(tint) if tint==Color("#d0be91") else paving_material(tint))
	var columns := maxi(1,ceili(area.size.x/2.0))
	var rows := maxi(1,ceili(area.size.y/2.0))
	var stride := area.size/Vector2(columns,rows)
	for x in range(columns):
		for z in range(rows):
			var p := area.position+Vector2(x,z)*stride
			var a := paving_at(p,field,origin,lift)
			var b := paving_at(p+Vector2(stride.x,0),field,origin,lift)
			var c := paving_at(p+Vector2(0,stride.y),field,origin,lift)
			var d := paving_at(p+stride,field,origin,lift)
			for point in [a,b,c,b,d,c]:
				mesh.surface_set_normal(Vector3.UP)
				mesh.surface_set_uv(Vector2(point.x,point.z)+origin)
				mesh.surface_add_vertex(point)
	mesh.surface_end()
	add_surface(chunk,mesh)

static func paving_at(p: Vector2,field: Heights,origin: Vector2,lift: float) -> Vector3:
	return Vector3(p.x-origin.x,YardDressing.surface_height(field,p)+lift,p.y-origin.y)

static func add_surface(chunk: Node3D,mesh: ImmediateMesh) -> void:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	chunk.add_child(node)

static func yard(chunk: Node3D,field: Heights,origin: Vector2,center: Vector2,front: Vector2) -> void:
	var side := Vector2(front.y,-front.x)
	var angle := atan2(front.x,front.y)
	var tile := Rect2(origin,Vector2.ONE*Grid.CHUNK_SIZE).grow(-0.3)
	for index in range(7):
		var at := center+side*(float(index)-3.0)*0.61
		if tile.has_point(at): block(chunk,field,origin,at,Vector3(0.08,0.82,0.09),0.41,Color("#8b8061"),angle)
	for h in [0.28,0.63]:
		for index in range(6):
			var at := center+side*(float(index)-2.5)*0.61
			if tile.has_point(at+side*0.31) and tile.has_point(at-side*0.31):
				block(chunk,field,origin,at,Vector3(0.62,0.08,0.08),h,Color("#756b51"),angle)
	var line_at := center+front*0.94
	if tile.has_point(line_at+side*1.15) and tile.has_point(line_at-side*1.15):
		for sign_value in [-1,1]:
			block(chunk,field,origin,line_at+side*1.10*sign_value,Vector3(0.07,1.75,0.07),0.875,Color("#7c6b50"))
		block(chunk,field,origin,line_at,Vector3(2.20,0.028,0.028),1.66,Color("#625b48"),angle)
		block(chunk,field,origin,line_at,Vector3(0.74,0.52,0.04),1.42,Color("#c9b992"),angle)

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
