extends RefCounted
## Ground-floor residential dressing. Cosmetic additions never add loot slots.
const Routes = preload("res://scripts/open_world/survival/interior_routes.gd")
const Detail = preload("res://scripts/open_world/survival/furniture_detail.gd")
const Photo = preload("res://scripts/open_world/terrain/photographic_surfaces.gd")
static var rug_material: ShaderMaterial

static func fits(room,rect: Rect2) -> bool:
	if not Rect2(-room.room_width*0.5+0.24,-room.room_depth*0.5+0.24,room.room_width-0.48,room.room_depth-0.48).encloses(rect): return false
	for obstacle in room.solid_footprints:
		if rect.grow(0.10).intersects(obstacle): return false
	return true

# Preserve every previously reachable grid point outside the new item's own
# clearance envelope, including access to containers and both rear rooms.
static func add_furniture(room,key: String,size: Vector3,candidates: Array[Vector2],yaw: float = 0.0) -> bool:
	var before := Routes.new()
	before.update(room)
	var entry: Vector2 = room.entry_point()
	if not before.free_point(entry): return false
	var start: Vector2i = before.closest_cell(entry)
	if not before.grid.region.has_point(start): return false
	var reachable: Dictionary = connected(before,start)
	for p in candidates:
		var rect := Rect2(p-Vector2(size.x,size.z)*0.5,Vector2(size.x,size.z))
		if not fits(room,rect) or rect.grow(0.65).has_point(entry) or rect.grow(0.65).has_point(entry-Vector2(0,1.1)): continue
		room.solid_footprints.append(rect)
		var after := Routes.new()
		after.update(room)
		room.solid_footprints.pop_back()
		var accessible: Dictionary = connected(after,start)
		var safe: bool = true
		for cell in reachable:
			if rect.grow(Routes.RADIUS+0.02).has_point(Vector2(cell)*Routes.STEP): continue
			if not accessible.has(cell):
				safe = false
				break
		if not safe: continue
		# Preserve an approach to each searchable piece of furniture.
		for item in room.containers:
			var target := Vector2(item.at.x,item.at.z)
			var found: bool = false
			for cell in accessible:
				var q: Vector2 = Vector2(cell)*Routes.STEP
				var nearest := Vector2(clampf(q.x,target.x-item.size.x*0.5,target.x+item.size.x*0.5),clampf(q.y,target.y-item.size.z*0.5,target.y+item.size.z*0.5))
				if q.distance_to(nearest)<=1.1:
					found = true
					break
			if not found: safe = false
		if not safe: continue
		var node: MeshInstance3D = room.furniture(key,Vector3(p.x,size.y*0.5,p.y),size,Color("#827964"),true,yaw)
		node.set_meta("scene17_furniture",true)
		return true
	return false

static func connected(routes: Routes,start: Vector2i) -> Dictionary:
	var result: Dictionary = {}
	if not routes.grid.region.has_point(start) or routes.grid.is_point_solid(start): return result
	var queue: Array[Vector2i] = [start]
	result[start] = true
	var i: int = 0
	while i<queue.size():
		var cell: Vector2i = queue[i]
		i += 1
		for offset in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			var next: Vector2i = cell+offset
			if result.has(next) or not routes.grid.region.has_point(next) or routes.grid.is_point_solid(next): continue
			result[next] = true
			queue.append(next)
	return result

static func dress(room) -> void:
	var w: float = room.room_width*0.5
	var d: float = room.room_depth*0.5
	var sofa: Array[Vector2] = [Vector2(w-0.68,d-1.05),Vector2(-w+0.68,d-1.05),Vector2(w-0.68,1.75)]
	var stove: Array[Vector2] = [Vector2(-w+0.65,-d+1.65),Vector2(-0.52,-d+0.65),Vector2(-w+0.55,-d+0.65)]
	add_furniture(room,"loungeSofa",Vector3(0.68,0.79,1.38),sofa,PI*0.5)
	add_furniture(room,"kitchenStove",Vector3(0.58,0.90,0.60),stove)
	# Small worn rug: no thickness that affects the player or furniture.
	if rug_material==null:
		rug_material = ShaderMaterial.new()
		rug_material.shader = preload("res://shaders/interior_woven_rug.gdshader")
	var rug := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(minf(room.room_width*0.30,1.65),minf(room.room_depth*0.22,1.50))
	rug.mesh = plane
	rug.material_override = rug_material
	var rug_center := Vector2(0,d*0.22)
	var entry: Vector2 = room.entry_point()
	for candidate in [Vector2(w*0.36,d*0.30),Vector2(-w*0.36,d*0.30),Vector2(0,d*0.17)]:
		var rect := Rect2(candidate-plane.size*0.5,plane.size)
		if fits(room,rect) and not rect.grow(0.45).has_point(entry-Vector2(0,1.0)):
			rug_center = candidate
			break
	rug.position = Vector3(rug_center.x,0.023,rug_center.y)
	rug.name = "WornLivingRug"
	rug.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	room.add_child(rug)
	# Low-profile finish on the back wall, deliberately not the front cutaway.
	var trim = room.box(Vector3(0,0.48,-d+0.249),Vector3(room.room_width-0.49,0.075,0.025),Color("#776d56"),false)
	trim.set_meta("scene17_trim",true)
	var backsplash = room.box(Vector3(-w*0.51,0.93,-d+0.25),Vector3(w-0.40,0.47,0.025),Color("#a5a79a"),false)
	backsplash.material_override = Photo.architecture("plaster_worn",Color("#c3c2ab"),0.8)
	backsplash.set_meta("scene17_trim",true)
	# Personal objects on existing furniture. All are local to the existing
	# supporting footprint and have no independent collision or interaction.
	for item in room.containers:
		if item.slot!="cabinet": continue
		var holder := Node3D.new()
		item.label.get_parent().add_child(holder)
		holder.position = Vector3(0,item.size.y*0.5+0.005,0)
		var groups: Dictionary = {}
		Detail.part(groups,"paper",Vector3(-0.12,0.024,0.01),Vector3(0.19,0.045,0.24),0.004)
		Detail.part(groups,"cloth",Vector3(-0.10,0.053,0.015),Vector3(0.17,0.018,0.22),0.003)
		Detail.cylinder(groups,"paint",Vector3(0.15,0.075,0.0),0.045,0.15)
		Detail.cylinder(groups,"dark",Vector3(0.15,0.153,0.0),0.028,0.015)
		Detail.cylinder(groups,"metal",Vector3(0.03,0.035,0.15),0.045,0.07)
		var mesh := ArrayMesh.new()
		for key in groups:
			var st: SurfaceTool = groups[key]
			st.set_material(Detail.material(key))
			st.commit(mesh)
		var props := MeshInstance3D.new()
		props.name = "DomesticObjects"
		props.mesh = mesh
		holder.add_child(props)
		room.decor_count += 1
	room.set_meta("scene17_dressed",true)
