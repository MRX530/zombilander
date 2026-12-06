extends RefCounted
## Small, stable environmental narratives anchored to actual sites and vehicles.
## Props are not loot and never alter site histories or spawn populations.
const Yard = preload("res://scripts/open_world/terrain/yard_dressing.gd")
const Scenery = preload("res://scripts/open_world/terrain/scenery_assets.gd")
const Photo = preload("res://scripts/open_world/terrain/photographic_surfaces.gd")
const History = preload("res://scripts/open_world/generation/site_history.gd")
const Grid = preload("res://scripts/open_world/core/chunk_coordinates.gd")
const LIMIT: int = 2
static var canvas: Material
static var wood: Material
static var metal: Material
static var paper: Material
static var box_mesh: BoxMesh

static func safe(rect: Rect2,cell: Vector2i,data: Dictionary,roads,trees: Array,props: Array,occupied: Array) -> bool:
	for p in [rect.position,rect.end,Vector2(rect.position.x,rect.end.y),Vector2(rect.end.x,rect.position.y),rect.get_center()]:
		if roads.distance_at(p.x,p.y)<6.4 or not Yard.clear_point(p,cell,data.buildings,trees,props,0.65): return false
		if cell.x==1 and absf(p.x-48.0)<2.5: return false
	for other in occupied:
		if rect.grow(0.65).intersects(other): return false
	return true

static func layout(cell: Vector2i,data: Dictionary,roads,seed_value: int,trees: Array,props: Array,existing: Array) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not data.plaza.is_empty(): return result
	var occupied: Array = existing.duplicate()
	var anchors: Array[Dictionary] = []
	for prop in props:
		if prop.kind in ["pickup","sports","truck"]:
			anchors.append({"position":prop.position,"extent":prop.rect.size*0.5,"kind":"evacuation","site":"vehicle"})
	for lot in data.buildings:
		var history: String = History.describe(seed_value,lot.id,lot.kind)
		if history=="intact": continue
		var kind: String = {"ransacked":"ransacked","evacuated":"evacuation","abandoned":"camp"}[history]
		anchors.append({"position":lot.position,"extent":lot.footprint*0.5,"kind":kind,"site":lot.id})
	for anchor in anchors:
		var size := Vector2(2.65,2.05)
		var first: int = posmod(hash([seed_value,cell,anchor.site,anchor.position]),8)
		var placed: bool = false
		for distance in [1.85,2.65,3.45,4.25]:
			for i in range(8):
				var axis: Vector2 = Vector2.from_angle(float((first+i)%8)*TAU/8.0)
				var at: Vector2 = anchor.position+axis*(absf(axis.x)*anchor.extent.x+absf(axis.y)*anchor.extent.y+float(distance))
				var rect := Rect2(at-size*0.5,size)
				if not safe(rect,cell,data,roads,trees,props,occupied): continue
				result.append({"kind":anchor.kind,"site":anchor.site,"rect":rect})
				occupied.append(rect)
				placed = true
				break
			if placed: break
		if result.size()>=LIMIT: break
	return result

static func block(parent: Node3D,at: Vector3,size: Vector3,mat: Material,yaw: float = 0.0) -> void:
	if box_mesh==null: box_mesh = BoxMesh.new()
	var node := MeshInstance3D.new()
	node.mesh = box_mesh
	node.position = at
	node.scale = size
	node.rotation.y = yaw
	node.material_override = mat
	parent.add_child(node)

static func asset(parent: Node3D,key: String,at: Vector3,size: Vector3,yaw: float = 0.0) -> void:
	var node := Scenery.fit(key,size)
	if node==null: return
	node.position = at
	node.rotation.y = yaw
	parent.add_child(node)

static func solid(chunk: Node3D,origin: Vector2,center: Vector2,base: float,size: Vector3) -> void:
	var extent := Vector2(size.x,size.z)
	var rect := Rect2(center-extent*0.5,extent)
	var body := StaticBody3D.new()
	body.set_meta("story_solid",true)
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	body.add_child(collider)
	var p: Vector2 = center-origin
	body.position = Vector3(p.x,base+size.y*0.5,p.y)
	chunk.add_child(body)
	var rects: Array = chunk.get_meta("town_solids",[])
	rects.append(rect)
	chunk.set_meta("town_solids",rects)

static func tarp(parent: Node3D) -> void:
	# Sagging A-frame with a torn/open end, double-sided textured canvas.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(canvas)
	var a := Vector3(-0.82,0.10,-0.68)
	var b := Vector3(0.0,0.88,-0.68)
	var c := Vector3(0.82,0.10,-0.68)
	var d := Vector3(-0.82,0.10,0.63)
	var e := Vector3(0.08,0.63,0.63)
	var f := Vector3(0.82,0.10,0.63)
	for tri in [[a,d,e],[a,e,b],[b,e,f],[b,f,c]]:
		for i in range(3):
			var p: Vector3 = tri[i]
			st.set_uv(Vector2(p.x,p.z)*1.2)
			st.add_vertex(p)
	st.generate_normals()
	var node := MeshInstance3D.new()
	node.mesh = st.commit()
	parent.add_child(node)

static func woven_texture() -> ImageTexture:
	var image := Image.create(128,128,false,Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 25019
	for y in range(128):
		for x in range(128):
			var value: float = 0.76+0.08*sin(float(x)*PI*0.5)*sin(float(y)*PI*0.5)+0.06*rng.randf()
			image.set_pixel(x,y,Color(value,value,value))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

static func decorate(chunk: Node3D,cell: Vector2i,data: Dictionary,field,roads) -> void:
	var occupied: Array = chunk.get_meta("town_solids",[]).duplicate()
	for p in chunk.get_meta("scene11_clutter",[]): occupied.append(Rect2(p-Vector2.ONE*0.4,Vector2.ONE*0.8))
	var records := layout(cell,data,roads,field.world_seed,chunk.get_meta("art_trees",[]),chunk.get_meta("roadside_props",[]),occupied)
	chunk.set_meta("scene25_stories",records)
	if records.is_empty(): return
	if canvas==null:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color("#665d43")
		mat.albedo_texture = woven_texture()
		mat.roughness = 0.99
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		canvas = mat
		wood = Photo.architecture("wood_planks",Color("#7d694e"),1.0)
		metal = Photo.architecture("metal",Color("#626660"),1.0)
		paper = Photo.architecture("plaster_worn",Color("#c3b59a"),0.65)
	var origin := Vector2(cell)*Grid.CHUNK_SIZE
	for r in records:
		var at: Vector2 = r.rect.get_center()
		var base: float = Yard.surface_height(field,at)
		var scene := Node3D.new()
		scene.name = "Story_"+r.kind
		scene.position = Vector3(at.x-origin.x,base,at.y-origin.y)
		chunk.add_child(scene)
		var extent := Vector3(1.65,0.50,1.38)
		match r.kind:
			"camp":
				tarp(scene)
				block(scene,Vector3(0,0.075,0),Vector3(0.68,0.12,1.18),wood)
				block(scene,Vector3(0,0.16,-0.42),Vector3(0.62,0.15,0.28),canvas)
				asset(scene,"crate",Vector3(0.98,0,0.36),Vector3(0.40,0.40,0.40))
				extent = Vector3(2.38,0.88,1.38)
			"ransacked":
				# Barricade partially dismantled, scattered wooden slats and blocks.
				asset(scene,"pallet",Vector3(-0.48,0,0.12),Vector3(0.95,0.17,0.78),0.12)
				for i in range(3):
					block(scene,Vector3(-0.62+float(i)*0.40,0.38+float(i%2)*0.18,-0.35),Vector3(0.32,0.76,0.095),wood,-0.16+float(i)*0.14)
				block(scene,Vector3(-0.22,0.46,-0.43),Vector3(1.35,0.13,0.10),wood)
				asset(scene,"cinder",Vector3(0.58,0,0.19),Vector3(0.34,0.18,0.20),0.6)
				asset(scene,"trash",Vector3(0.70,0,0.56),Vector3(0.42,0.30,0.35))
				extent = Vector3(2.10,0.86,1.50)
			_:
				# Evacuees left packed crates and a pair of battered suitcases.
				asset(scene,"crate",Vector3(-0.62,0,-0.34),Vector3(0.54,0.48,0.54),0.12)
				asset(scene,"pallet",Vector3(-0.55,0,0.37),Vector3(0.86,0.13,0.73),-0.1)
				for i in range(2):
					var p := Vector3(0.45+float(i)*0.38,0.19,(-0.25 if i==0 else 0.38))
					block(scene,p,Vector3(0.59,0.37,0.40),canvas,0.12*float(i))
					block(scene,p+Vector3.UP*0.22,Vector3(0.23,0.08,0.08),metal)
					for side in [-1.0,1.0]: block(scene,p+Vector3(side*0.20,0,0.21),Vector3(0.045,0.37,0.035),wood)
				extent = Vector3(2.30,0.48,1.50)
		# Small flat papers are visual only; they remain inside the reserved area.
		for i in range(4):
			block(scene,Vector3(-0.64+0.42*float(i),0.025,0.88),Vector3(0.22,0.012,0.16),paper,float(i)*0.8)
		solid(chunk,origin,at,base,extent)
		scene.set_meta("story_kind",r.kind)
		scene.set_meta("story_site",r.site)
		prepare_static_batches(scene)


# Stories are static, noninteractive, and not subject to building cutaway.
# Group only the shared unit boxes, inside the original story root.
static func prepare_static_batches(scene:Node3D)->void:
	var groups:Dictionary={}
	for part in scene.get_children():
		if not part is MeshInstance3D or part.mesh!=box_mesh or not part.visible:continue
		if part.get_script()!=null or part.get_child_count()!=0 or part.material_overlay!=null or part.transparency!=0.0:continue
		var mat:=part.material_override as StandardMaterial3D
		if mat==null or mat.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED or mat.uv2_triplanar or (mat.uv1_triplanar and not mat.uv1_world_triplanar):continue
		var key:Array=[mat,part.cast_shadow,part.layers]
		if not groups.has(key):groups[key]=[]
		groups[key].append(part)
	var batches:Array[MultiMeshInstance3D]=[]
	for key in groups:
		var parts:Array=groups[key]
		if parts.size()<2:continue
		var mm:=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.mesh=box_mesh
		mm.instance_count=parts.size()
		var bounds:=AABB()
		var transforms:Array[Transform3D]=[]
		for i in range(parts.size()):
			var part:MeshInstance3D=parts[i]
			mm.set_instance_transform(i,part.transform)
			transforms.append(part.transform)
			var box:AABB=part.transform*part.get_aabb()
			bounds=box if i==0 else bounds.merge(box)
		mm.custom_aabb=bounds
		var batch:=MultiMeshInstance3D.new()
		batch.name="C7StoryBatch"
		batch.multimesh=mm
		batch.material_override=key[0]
		batch.cast_shadow=key[1]
		batch.layers=key[2]
		batch.set_meta("c7_story_parts",parts)
		batch.set_meta("c7_story_transforms",transforms)
		scene.add_child(batch,true)
		batches.append(batch)
	scene.set_meta("c7_story_batches",batches)
	set_batching(scene,true)

static func set_batching(scene:Node3D,enabled:bool)->void:
	for batch in scene.get_meta("c7_story_batches",[]):
		batch.visible=enabled
		for part in batch.get_meta("c7_story_parts",[]):
			part.visible=not enabled
