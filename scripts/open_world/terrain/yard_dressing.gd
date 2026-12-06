extends Node3D
## Deterministic, cosmetic environmental composition. No collisions, loot
## identities or new population entries. Shared meshes, at most six batches.
const Campus=preload("res://scripts/open_world/generation/campus_layout.gd")
const History = preload("res://scripts/open_world/generation/site_history.gd")
const Grid = preload("res://scripts/open_world/core/chunk_coordinates.gd")
const MeshBuilder = preload("res://scripts/open_world/terrain/chunk_mesh.gd")
const Scenery = preload("res://scripts/open_world/terrain/scenery_assets.gd")
const Photo = preload("res://scripts/open_world/terrain/photographic_surfaces.gd")
const MAX_ACCENTS: int = 18
const MAX_MARKS: int = 24
const MAX_CONTACT_MARKS: int = 18
const TYPES: Array[String] = ["crate","cinder","trash","pallet","tires"]
static var mark_material: StandardMaterial3D
var records: Array[Dictionary] = []
var marks: Array[Dictionary] = []
var grade_sampler:Callable
func ground_height(field,p:Vector2)->float:
	return float(grade_sampler.call(p)) if grade_sampler.is_valid() else surface_height(field,p)

## Use the actual piecewise planar rendered terrain, rather than the analytic
## height between vertices, to avoid floating/clipping on slopes.
static func surface_height(field, p: Vector2) -> float:
	var step: float = MeshBuilder.SPACING
	var x: float = floorf(p.x/step)*step
	var z: float = floorf(p.y/step)*step
	var u: float = (p.x-x)/step
	var v: float = (p.y-z)/step
	var a: float = field.height_at(x,z)
	var b: float = field.height_at(x+step,z)
	var c: float = field.height_at(x,z+step)
	var d: float = field.height_at(x+step,z+step)
	if u+v<=1.0: return a+(b-a)*u+(c-a)*v
	return d+(c-d)*(1.0-u)+(b-d)*(1.0-v)

static func clear_point(p: Vector2,cell: Vector2i,buildings: Array,trees: Array,props: Array,margin: float = 0.4) -> bool:
	var origin: Vector2 = Vector2(cell)*Grid.CHUNK_SIZE
	if not Rect2(origin+Vector2.ONE*margin,Vector2.ONE*(Grid.CHUNK_SIZE-2.0*margin)).has_point(p): return false
	for building in buildings:
		if Campus.path_contains(building,p,margin):return false
		var half: Vector2 = building.footprint*0.5
		if Rect2(building.position-half,half*2.0).grow(margin).has_point(p): return false
		var front: Vector2 = building.facing
		var relative: Vector2 = p-building.position
		var depth: float = half.x if absf(front.x)>0.5 else half.y
		if relative.dot(front)>depth-0.2 and relative.dot(front)<depth+3.0 and absf(relative.dot(Vector2(-front.y,front.x)))<1.0+margin: return false
	for tree in trees:
		if p.distance_to(tree.position)<0.55+margin: return false
	for prop in props:
		if prop.rect.grow(margin).has_point(p): return false
	return true

func describe(cell: Vector2i,seed_value: int,_field,roads,buildings: Array,trees: Array,props: Array) -> void:
	records.clear()
	marks.clear()
	var rng = RandomNumberGenerator.new()
	rng.seed = hash([seed_value,cell,0x7b3d9])
	for building in buildings:
		if building.kind=="street_mask":continue
		var front: Vector2 = building.facing
		var side = Vector2(-front.y,front.x)
		var half: Vector2 = building.footprint*0.5
		var depth: float = float(building.get("door_depth",half.x if absf(front.x)>0.5 else half.y))
		var width: float = half.y if absf(front.x)>0.5 else half.x
		var history: String = History.describe(seed_value,building.id,building.kind)
		# Worn access to each entrance. The mark is flat and cannot obstruct it.
		var entry: Vector2 = building.position+front*(depth+1.10)
		if marks.size()<MAX_MARKS and roads.distance_at(entry.x,entry.y)>3.8:
			marks.append({"position":entry,"axis":front,"size":Vector2(0.95,1.85),"tone":Color(0.30,0.25,0.17,0.43)})
		var sign_value: float = -1.0 if posmod(hash(building.id),2)==0 else 1.0
		# A small cluster at one side of each property, not in its doorway.
		for i in range(4):
			if records.size()>=MAX_ACCENTS: break
			var p: Vector2 = building.position+front*(depth+0.85+float(i%2)*0.56)+side*sign_value*(width+0.62+float(int(float(i)/2.0))*0.55)
			if roads.reserved(p.x,p.y,0.2) or not clear_point(p,cell,buildings,trees,props,0.45): continue
			var kind: String = ["cinder","trash","crate","pallet"][i] if building.kind=="house" else ["pallet","crate","trash","cinder"][i]
			if history=="ransacked": kind = ["crate","trash","cinder","trash"][i]
			elif history=="evacuated": kind = ["pallet","crate","tires","trash"][i]
			elif history=="intact" and i>=2: continue
			add_record(kind,p,rng)
		if history in ["ransacked","evacuated"] and marks.size()<MAX_MARKS:
			var trace: Vector2 = entry+side*sign_value*0.7
			if clear_point(trace,cell,buildings,trees,props,0.12): marks.append({"position":trace,"axis":front,"size":Vector2(0.38,0.75),"tone":Color(0.20,0.16,0.11,0.38)})
	# Ground stains and small remains near existing parked vehicles and bins.
	for prop in props:
		if not prop.kind in ["pickup","sports","truck","dumpster","barrel"]: continue
		var axis = Vector2(cos(float(prop.yaw)),sin(float(prop.yaw)))
		var p: Vector2 = prop.position+axis*(float(prop.size.x)*0.5+0.28)
		if marks.size()<MAX_MARKS and Rect2(Vector2(cell)*Grid.CHUNK_SIZE+Vector2.ONE,Vector2.ONE*(Grid.CHUNK_SIZE-2.0)).has_point(p):
			marks.append({"position":p,"axis":axis,"size":Vector2(0.60,0.95),"tone":Color(0.13,0.12,0.09,0.46)})
		if records.size()>=MAX_ACCENTS: continue
		var q: Vector2 = prop.position+axis*(float(prop.size.x)*0.5+0.75)
		if roads.distance_at(q.x,q.y)>3.5 and clear_point(q,cell,buildings,trees,props,0.42):
			add_record("tires" if prop.kind in ["pickup","sports","truck"] else "trash",q,rng)

func add_record(kind: String,p: Vector2,rng: RandomNumberGenerator) -> void:
	for prior in records:
		if p.distance_to(prior.position)<0.55: return
	records.append({"kind":kind,"position":p,"yaw":rng.randf_range(-PI,PI),"scale":rng.randf_range(0.78,1.12)})

func setup(cell: Vector2i,seed_value: int,field,roads,buildings: Array,trees: Array,props: Array,sampler:Callable=Callable()) -> void:
	grade_sampler=sampler
	set_meta("yard_dressing",true)
	describe(cell,seed_value,field,roads,buildings,trees,props)
	var origin: Vector2 = Vector2(cell)*Grid.CHUNK_SIZE
	for kind in TYPES:
		var mesh: ArrayMesh = Scenery.mesh_for(kind)
		if mesh==null: continue
		var selected: Array[Dictionary] = []
		for record in records:
			if record.kind==kind: selected.append(record)
		if selected.is_empty(): continue
		var dimensions: Vector3 = {"crate":Vector3(0.43,0.43,0.43),"cinder":Vector3(0.33,0.16,0.18),"trash":Vector3(0.37,0.30,0.35),"pallet":Vector3(0.65,0.11,0.57),"tires":Vector3(0.42,0.30,0.42)}[kind]
		var scale_factor: Vector3 = dimensions/mesh.get_aabb().size
		var mm = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = selected.size()
		for i in range(selected.size()):
			var record: Dictionary = selected[i]
			var p: Vector2 = record.position
			var local: Vector2 = p-origin
			mm.set_instance_transform(i,Transform3D(Basis(Vector3.UP,float(record.yaw)).scaled(scale_factor*float(record.scale)),Vector3(local.x,ground_height(field,p)+0.015,local.y)))
		var batch = MultiMeshInstance3D.new()
		batch.multimesh = mm
		batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(batch)
	# Additional contact occlusion for static structures and parked vehicles.
	# Shares the existing flat detail mesh; no extra draw batch per chunk.
	var contact_marks: Array[Dictionary] = []
	for building in buildings:
		if building.kind=="street_mask":continue
		if contact_marks.size()>=MAX_CONTACT_MARKS: break
		var half: Vector2 = building.footprint*0.5
		var front: Vector2 = building.facing
		var side: Vector2 = Vector2(-front.y,front.x)
		var depth: float = half.x if absf(front.x)>0.5 else half.y
		var width: float = half.y if absf(front.x)>0.5 else half.x
		for sign_value in [-1.0,1.0]:
			if contact_marks.size()>=MAX_CONTACT_MARKS: break
			contact_marks.append({"position":building.position+side*float(sign_value)*(width+0.08),"axis":front,"size":Vector2(0.52,depth+0.20),"tone":Color(0.035,0.045,0.035,0.42)})
	for prop in props:
		if contact_marks.size()>=MAX_CONTACT_MARKS: break
		if not prop.kind in ["pickup","sports","truck","dumpster","barrel"]: continue
		var axis = Vector2(sin(float(prop.yaw)),cos(float(prop.yaw)))
		contact_marks.append({"position":prop.position,"axis":axis,"size":Vector2(float(prop.size.x)*0.64,float(prop.size.z)*0.56),"tone":Color(0.035,0.045,0.035,0.54)})
	if not marks.is_empty() or not contact_marks.is_empty(): build_marks(origin,field,contact_marks)
	build_residential_courts(cell,origin,field,roads,buildings,trees,props)

func mark_vertex(st: SurfaceTool,origin: Vector2,field,p: Vector2,tone: Color) -> void:
	st.set_color(tone)
	st.add_vertex(Vector3(p.x-origin.x,ground_height(field,p)+0.04,p.y-origin.y))

func build_marks(origin: Vector2,field,contacts: Array[Dictionary] = []) -> void:
	if mark_material==null:
		mark_material = StandardMaterial3D.new()
		mark_material.vertex_color_use_as_albedo = true
		mark_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mark_material.cull_mode = BaseMaterial3D.CULL_DISABLED
		mark_material.roughness = 1.0
		mark_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var all_marks: Array[Dictionary] = marks.duplicate()
	all_marks.append_array(contacts)
	for record in all_marks:
		var p: Vector2 = record.position
		var forward: Vector2 = record.axis.normalized()
		var side = Vector2(-forward.y,forward.x)
		var size: Vector2 = record.size
		var tone: Color = record.tone
		var edge: Color = Color(tone.r,tone.g,tone.b,0.0)
		for i in range(12):
			var a: float = TAU*float(i)/12.0
			var b: float = TAU*float(i+1)/12.0
			var q: Vector2 = p+side*cos(a)*size.x+forward*sin(a)*size.y
			var r: Vector2 = p+side*cos(b)*size.x+forward*sin(b)*size.y
			# Two radial bands follow the terrain more closely than one large fan.
			var qm: Vector2 = p.lerp(q,0.5)
			var rm: Vector2 = p.lerp(r,0.5)
			var mid: Color = tone.lerp(edge,0.36)
			mark_vertex(st,origin,field,p,tone)
			mark_vertex(st,origin,field,qm,mid)
			mark_vertex(st,origin,field,rm,mid)
			mark_vertex(st,origin,field,qm,mid)
			mark_vertex(st,origin,field,q,edge)
			mark_vertex(st,origin,field,r,edge)
			mark_vertex(st,origin,field,qm,mid)
			mark_vertex(st,origin,field,r,edge)
			mark_vertex(st,origin,field,rm,mid)
	st.generate_normals()
	var visual = MeshInstance3D.new()
	visual.mesh = st.commit()
	visual.material_override = mark_material
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(visual)

func set_detail(tier: int,quality: int) -> void:
	visible = tier==0 and quality>0

## Terrain-conforming, nonblocking courtyard and walkways. Each surface is
## tessellated at half-metre intervals and uses a shared worn concrete material.
static var court_material:Material
static var court_edge_material:Material

func court_vertex(st:SurfaceTool,p:Vector2,origin:Vector2,field,tint:Color,offset:float)->void:
	st.set_normal(Vector3.UP)
	st.set_uv(p*.75)
	st.set_color(tint)
	st.add_vertex(Vector3(p.x-origin.x,ground_height(field,p)+offset,p.y-origin.y))

func court_surface(st:SurfaceTool,rect:Rect2,origin:Vector2,field,tint:Color,offset:float=.035)->void:
	var nx:int=maxi(1,ceili(rect.size.x/.48))
	var nz:int=maxi(1,ceili(rect.size.y/.48))
	for x in range(nx):
		for z in range(nz):
			var a:Vector2=rect.position+rect.size*Vector2(float(x)/nx,float(z)/nz)
			var b:Vector2=rect.position+rect.size*Vector2(float(x+1)/nx,float(z)/nz)
			var c:Vector2=rect.position+rect.size*Vector2(float(x+1)/nx,float(z+1)/nz)
			var d:Vector2=rect.position+rect.size*Vector2(float(x)/nx,float(z+1)/nz)
			for p in [a,b,c,a,c,d]:court_vertex(st,p,origin,field,tint,offset)

func court_clear(rect:Rect2,roads,trees:Array,props:Array)->bool:
	for p in [rect.position,Vector2(rect.end.x,rect.position.y),rect.end,Vector2(rect.position.x,rect.end.y)]:
		if roads.reserved(p.x,p.y,.12):return false
	for tree in trees:
		if rect.grow(.40).has_point(tree.position):return false
	for prop in props:
		if rect.intersects(prop.rect.grow(.15)):return false
	return true

func build_residential_courts(_cell:Vector2i,origin:Vector2,field,roads,buildings:Array,trees:Array,props:Array)->void:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var edges:=SurfaceTool.new()
	edges.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count:int=0
	for lot in buildings:
		if lot.kind=="street_mask":continue
		if lot.kind!="house" or lot.get("scale_v3",false) or not lot.has("court_rect"):continue
		var rect:Rect2=lot.court_rect
		if not court_clear(rect,roads,trees,props):continue
		var tint_index:int=posmod(hash(lot.id),4)
		var tint:Color=[Color("#a69c85"),Color("#96978d"),Color("#a49a84"),Color("#8c8b7d")][tint_index]
		court_surface(st,rect,origin,field,tint)
		# Expansion joints and chipped borders are physically layered but only a
		# few centimetres high, so the courtyard does not alter navigation.
		var horizontal:bool=rect.size.x>rect.size.y
		var span:float=rect.size.x if horizontal else rect.size.y
		for i in range(1,ceili(span/1.25)):
			var at:float=float(i)*1.25
			var seam:=Rect2(rect.position+Vector2(at,0),Vector2(.025,rect.size.y)) if horizontal else Rect2(rect.position+Vector2(0,at),Vector2(rect.size.x,.025))
			if rect.encloses(seam):court_surface(edges,seam,origin,field,Color("#615b4f"),.042)
		for border in [Rect2(rect.position,Vector2(rect.size.x,.075)),Rect2(Vector2(rect.position.x,rect.end.y-.075),Vector2(rect.size.x,.075)),Rect2(rect.position,Vector2(.075,rect.size.y)),Rect2(Vector2(rect.end.x-.075,rect.position.y),Vector2(.075,rect.size.y))]:
			court_surface(edges,border,origin,field,Color("#706b59"),.045)
		count+=1
	if count==0:return
	if court_material==null:
		var mat:StandardMaterial3D=Photo.architecture("plaster_worn",Color.WHITE,1.4)
		if mat==null:mat=StandardMaterial3D.new()
		mat=mat.duplicate() as StandardMaterial3D
		mat.vertex_color_use_as_albedo=true
		mat.cull_mode=BaseMaterial3D.CULL_DISABLED
		court_material=mat
	if court_edge_material==null:
		var mat:=StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo=true
		mat.roughness=.98
		mat.cull_mode=BaseMaterial3D.CULL_DISABLED
		court_edge_material=mat
	var surface:=MeshInstance3D.new()
	surface.name="RegionalCourtyardSurface"
	surface.mesh=st.commit()
	surface.material_override=court_material
	surface.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(surface)
	var border:=MeshInstance3D.new()
	border.name="RegionalCourtyardJoints"
	border.mesh=edges.commit()
	border.material_override=court_edge_material
	border.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(border)
	set_meta("regional_courts",count)
