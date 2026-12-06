extends RefCounted
## A deliberately composed reference block: western residential frontage and
## its corner store. Only these three sectors use the new architectural kit.
const Tropical = preload("res://scripts/open_world/terrain/tropical_pilot.gd")
const Grid = preload("res://scripts/open_world/core/chunk_coordinates.gd")
const Yard = preload("res://scripts/open_world/terrain/yard_dressing.gd")
const Photo = preload("res://scripts/open_world/terrain/photographic_surfaces.gd")
const Assembly = preload("res://scripts/open_world/scale/scale_assembly.gd")
const Spec = preload("res://resources/open_world/scale_v3.tres")
const CELLS = [Vector2i(-2,0),Vector2i(-1,0),Vector2i(0,0)]
static var box_mesh: BoxMesh
static var drum_mesh: CylinderMesh

static func enabled(cell: Vector2i) -> bool:
	return cell in CELLS

## Rectangular concrete courtyards extend beside the frontage. Every tile
## stays outside the road, the building and the adjacent parcel.
static func layout(cell: Vector2i,data: Dictionary,roads) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not enabled(cell): return result
	var tile := Rect2(Vector2(cell)*Grid.CHUNK_SIZE,Vector2.ONE*Grid.CHUNK_SIZE).grow(-0.25)
	for lot in data.buildings:
		if not lot.get("scale_v3",false) or not lot.kind in ["house","shop"]: continue
		var size: Vector3 = Spec.dimensions(lot.kind,lot.variant)
		var half: Vector2 = lot.footprint*0.5
		var front: Vector2 = lot.facing
		# The narrow front setback is only enough for the existing sidewalk.
		# Put the main forecourt beside the house, parallel to its depth.
		var choices: Array = [1.0,-1.0] if posmod(hash(lot.id),2)==0 else [-1.0,1.0]
		for side in choices:
			var width: float = 3.20
			var depth: float = minf(5.6,size.z-0.8)
			var center: Vector2 = lot.position+Vector2(side*(half.x+width*0.5+0.20),front.y*(half.y-depth*0.5))
			var rect := Rect2(center-Vector2(width,depth)*0.5,Vector2(width,depth))
			var safe: bool = tile.encloses(rect)
			for p in corners(rect):
				if roads.distance_at(p.x,p.y)<5.94: safe = false
			for other in data.buildings:
				if rect.grow(0.10).intersects(Rect2(other.position-other.footprint*0.5,other.footprint)): safe = false
			for prior in result:
				if rect.grow(0.30).intersects(prior.rect): safe = false
			if safe:
				result.append({"site":lot.id,"rect":rect,"kind":lot.kind,"side":side})
				break
	return result

static func corners(rect: Rect2) -> Array[Vector2]:
	return [rect.position,Vector2(rect.end.x,rect.position.y),rect.end,Vector2(rect.position.x,rect.end.y),rect.get_center()]

## Low perimeter segments flank the entry instead of closing it. Axis-aligned
## collider, terrain-conforming position and navigation footprint agree.
static func wall_layout(cell: Vector2i,data: Dictionary,roads,trees: Array,props: Array,domestic: Array) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for court in layout(cell,data,roads):
		var lot: Dictionary = {}
		for candidate in data.buildings:
			if candidate.id==court.site: lot=candidate; break
		if lot.is_empty() or lot.kind!="house": continue
		var rect: Rect2 = court.rect
		var side: float = court.side
		# Side boundary encloses one edge but leaves both ends open for circulation.
		for offset in [-1.15,1.15]:
			var center := Vector2(rect.get_center().x+side*(rect.size.x*0.5-0.16),rect.get_center().y+offset)
			var bounds := Rect2(center-Vector2(0.32,2.10)*0.5,Vector2(0.32,2.10))
			var safe: bool = true
			for p in corners(bounds):
				if roads.distance_at(p.x,p.y)<6.05 or not Yard.clear_point(p,cell,data.buildings,trees,props,0.25): safe=false
			for record in domestic:
				if bounds.grow(0.30).intersects(record.rect): safe=false
			if safe: result.append({"site":lot.id,"rect":bounds,"height":0.76})
	return result

static func material(key: String,tint: Color,scale: float = 1.0) -> Material:
	return Photo.architecture(key,tint,scale)

static func box(parent: Node3D,at: Vector3,size: Vector3,mat: Material) -> MeshInstance3D:
	if box_mesh==null: box_mesh=BoxMesh.new()
	var node := MeshInstance3D.new()
	node.mesh=box_mesh
	node.position=at
	node.scale=size
	node.material_override=mat
	parent.add_child(node)
	return node

static func drum(parent: Node3D,at: Vector3,size: Vector3,mat: Material) -> void:
	if drum_mesh==null:
		drum_mesh=CylinderMesh.new()
		drum_mesh.height=1.0
		drum_mesh.top_radius=0.5
		drum_mesh.bottom_radius=0.5
		drum_mesh.radial_segments=20
	var node := MeshInstance3D.new()
	node.mesh=drum_mesh
	node.position=at
	node.scale=size
	node.material_override=mat
	parent.add_child(node)

static func architecture(house: Node3D,lot: Dictionary) -> void:
	if not enabled(lot.cell) or not lot.kind in ["house","shop"]: return
	var size: Vector3 = house.dimensions
	var style: int = posmod(int(lot.slot)+lot.cell.x+4,3)
	var palette: Array[Color] = [Color("#9b9f80"),Color("#9faea7"),Color("#bca68a")]
	var concrete: Material = material("plaster_worn",Color("#a9a18a"),1.4)
	var trim: Material = material("plaster_worn",Color("#b6b5a2"),1.4)
	var iron: Material = material("metal",Color("#666c67"),0.75)
	var wood: Material = material("wood_planks",Color("#786c52"),0.9)
	var dark: Material = Assembly.painted_wall(Color("#384540"))
	var detail := Node3D.new()
	detail.name="ReferenceArchitecture"
	house.add_child(detail)
	if lot.kind=="house":
		var h: float = size.y*0.73
		# Replace the timber-dominated exterior with weathered stucco masonry.
		for child in house.get_children():
			if child is MeshInstance3D and child.material_override is ShaderMaterial and (child.has_meta("scene09_wall_panel") or (child.scale.y>1.6 and minf(child.scale.x,child.scale.z)<0.30)):
				child.material_override=Assembly.painted_wall(palette[style])
		# Two houses use a different architectural typology: a flat concrete
		# roof with a parapet, not a painted version of the old metal gable.
		if style==0:
			for child in house.get_children():
				if child.has_meta("roof_style"):
					house.remove_child(child)
					child.free()
					break
			var slab := box(detail,Vector3(0,h+0.12,0),Vector3(size.x+0.40,0.24,size.z+0.40),concrete)
			slab.set_meta("flat_slab",true)
			for side in [-1.0,1.0]:
				box(detail,Vector3(side*(size.x*0.5+0.06),h+0.46,0),Vector3(0.22,0.44,size.z+0.36),trim)
				box(detail,Vector3(0,h+0.46,side*(size.z*0.5+0.06)),Vector3(size.x+0.36,0.44,0.22),trim)
			box(detail,Vector3(size.x*0.28,h+0.43,-size.z*0.24),Vector3(0.80,0.38,0.70),iron)
			house.set_meta("scene15_flat_roof",true)
			house.set_meta("residential_roof_style","concrete_flat")
		# Side and rear openings have substantial surrounds and shutters; the
		# existing wall collider is untouched, so these are not new entrances.
		for side in [-1.0,1.0]:
			var x: float=side*(size.x*0.5+0.09)
			for along in [-0.26,0.25]:
				var detail_z: float=size.z*along
				box(detail,Vector3(x,1.51,detail_z),Vector3(0.13,1.18,1.62),trim)
				box(detail,Vector3(x+side*0.075,1.51,detail_z),Vector3(0.04,0.91,1.33),dark)
				box(detail,Vector3(x+side*0.08,0.98,detail_z),Vector3(0.30,0.13,1.78),concrete)
				for offset in [-0.49,-0.24,0.0,0.24,0.49]:
					box(detail,Vector3(x+side*0.12,1.51,detail_z+offset),Vector3(0.034,0.91,0.018 if Tropical.enabled(lot.id) else 0.036),iron)
				if style==1:
					box(detail,Vector3(x+side*0.12,1.51,detail_z-0.48),Vector3(0.05,0.93,0.44),wood)
			box(detail,Vector3(x,0.39,0),Vector3(0.12,0.68,size.z-0.1),concrete)
			box(detail,Vector3(x,h-0.14,0),Vector3(0.20,0.14,size.z+0.26),trim)
		# Wrap the front porch with a deep fascia and soffit (no posts in the path).
		var z: float=size.z*0.5
		box(detail,Vector3(0,h-0.08,z+0.48),Vector3(size.x+0.08,0.15,1.10),iron)
		box(detail,Vector3(0,h-0.19,z+1.03),Vector3(size.x+0.12,0.20,0.12),trim)
		for side in [-1.0,1.0]:
			box(detail,Vector3(side*(size.x*0.5-0.20),h*0.50,z+0.10),Vector3(0.26,h-0.10,0.18),concrete)
		# Rear utility window and service conduit read from the oblique camera.
		box(detail,Vector3(0,1.65,-size.z*0.5-0.06),Vector3(1.56,0.75,0.12),trim)
		box(detail,Vector3(0,1.65,-size.z*0.5-0.14),Vector3(1.28,0.53,0.04),dark)
	else:
		# Flat roof of the corner store becomes a parapet and utility roof.
		var y: float=size.y+0.17
		for side in [-1.0,1.0]:
			box(detail,Vector3(side*(size.x*0.5-0.12),y,0),Vector3(0.24,0.34,size.z),concrete)
			box(detail,Vector3(0,y,side*(size.z*0.5-0.12)),Vector3(size.x,0.34,0.24),concrete)
		box(detail,Vector3(size.x*0.26,size.y+0.09,-size.z*0.27),Vector3(1.24,0.18,1.24),concrete)
		drum(detail,Vector3(size.x*0.26,size.y+0.61,-size.z*0.27),Vector3(1.04,0.86,1.04),iron)
		drum(detail,Vector3(size.x*0.26,size.y+1.06,-size.z*0.27),Vector3(1.08,0.07,1.08),iron)
	batch(detail)
	house.set_meta("scene15_reference_architecture",true)
	Tropical.dress(house,lot)

## Group all shared meshes by material; preserve transforms and shadows.
static func batch(parent: Node3D) -> void:
	var groups: Dictionary = {}
	var count: int = 0
	for node in parent.get_children():
		if not node is MeshInstance3D: continue
		var key: Array = [node.mesh,node.material_override]
		if not groups.has(key): groups[key]=[]
		groups[key].append(node.transform)
		count+=1
		parent.remove_child(node)
		node.free()
	for key in groups:
		var mm := MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.mesh=key[0]
		mm.instance_count=groups[key].size()
		for i in range(mm.instance_count): mm.set_instance_transform(i,groups[key][i])
		var node := MultiMeshInstance3D.new()
		node.multimesh=mm
		node.material_override=key[1]
		node.set_meta("scene15_transforms",groups[key])
		parent.add_child(node)
	parent.set_meta("scene15_pieces",count)

static func wall(chunk: Node3D,field,origin: Vector2,record: Dictionary,abandoned:bool=false,tile_court:bool=false) -> void:
	var rect: Rect2=record.rect
	var p: Vector2=rect.get_center()
	var ground: float=Yard.surface_height(field,p)
	var height: float=record.height
	var c:=Vector3(p.x-origin.x,ground,p.y-origin.y)
	var wall_node:=Node3D.new()
	wall_node.name="ReferenceBoundary"
	chunk.add_child(wall_node)
	var masonry: Material=material("brick",Color("#8d7967"),1.2)
	var cap: Material=material("plaster_worn",Color("#b2a58d"),1.4)
	if tile_court:
		# Sand-coloured courtyard boundary with broken terracotta ventilation
		# blocks, capped pillars and old iron. Preserve existing solid extent.
		wall_node.set_meta("tile_court_boundary",true)
		var stucco:Material=material("plaster_worn",Color("#9e9178"),.85)
		var clay:Material=material("brick",Color("#a07150"),.55)
		var iron:Material=material("metal",Color("#645849"),.50)
		box(wall_node,c+Vector3.UP*.17,Vector3(rect.size.x,.34,rect.size.y),stucco)
		var inner:float=rect.size.y-.56
		for j in range(6):
			var z:float=-inner*.5+inner*(float(j)+.5)/6.0
			if j==3 and posmod(roundi(p.y*10),2)==0:continue
			box(wall_node,c+Vector3(0,.54,z-.075),Vector3(rect.size.x*.74,.33,.055),clay)
			box(wall_node,c+Vector3(0,.40,z),Vector3(rect.size.x*.74,.052,.15),clay)
			box(wall_node,c+Vector3(0,.67,z),Vector3(rect.size.x*.74,.052,.15),clay)
			box(wall_node,c+Vector3(0,.535,z+.062),Vector3(.025,.22,.025),iron)
		for span in [[-rect.size.y*.5,-.12],[.12,rect.size.y*.5]]:
			box(wall_node,c+Vector3(0,.73,(span[0]+span[1])*.5),Vector3(rect.size.x+.04,.065,span[1]-span[0]),cap)
	elif abandoned:
		# Preserve the original foundation, clearance and solid collider. Break
		# the exposed rails and cap visually with real gaps and bent metal.
		wall_node.set_meta("authored_corroded_boundary",true)
		var cement:Material=material("plaster_worn",Color("#827c67"),.85)
		var aged_cap:Material=material("plaster_worn",Color("#9b9480"),.75)
		var oxidized:Material=material("metal",Color("#86664d"),.48)
		var old_iron:Material=material("metal",Color("#525649"),.48)
		var core:Material=material("brick",Color("#927a61"),.65)
		var half:float=rect.size.y*.5
		box(wall_node,c+Vector3.UP*.155,Vector3(rect.size.x,.31,rect.size.y),cement)
		var notched:bool=posmod(roundi(p.y*10.0),2)==0
		# Uneven coping with a physically exposed masonry core.
		if notched:
			for span in [[-half,-.27],[.10,half]]:
				var a:float=span[0];var b:float=span[1]
				box(wall_node,c+Vector3(0,.345,(a+b)*.5),Vector3(rect.size.x+.03,.07,b-a),aged_cap)
			for j in range(3):
				box(wall_node,c+Vector3(0,.33,-.22+j*.11),Vector3(rect.size.x*.83,.04+j%2*.02,.085),core)
		else:
			box(wall_node,c+Vector3.UP*.345,Vector3(rect.size.x+.025,.065,rect.size.y),aged_cap)
		for j in range(1,10):
			var z:float=lerpf(-half+.16,half-.16,float(j)/10.0)
			if notched and j in [5,6]:
				box(wall_node,c+Vector3(0,.42,z),Vector3(.032,.11,.028),oxidized)
				continue
			var rail:=box(wall_node,c+Vector3(0,.548,z),Vector3(.035,.36,.027),oxidized if j%3!=0 else old_iron)
			if notched and j==7:
				rail.rotation.x=.24;rail.position.z+=.04
		if notched:
			for span in [[-half+.10,-.27],[.30,half-.10]]:
				var a:float=span[0];var b:float=span[1]
				box(wall_node,c+Vector3(0,.73,(a+b)*.5),Vector3(.055,.043,b-a),oxidized)
			var bent:=box(wall_node,c+Vector3(.045,.695,.15),Vector3(.052,.043,.31),oxidized)
			bent.rotation.x=.38
		else:
			box(wall_node,c+Vector3.UP*.73,Vector3(.052,.043,rect.size.y-.20),old_iron)
		cap=aged_cap
	elif Tropical.enabled(record.site):
		var iron: Material=material("metal",Color("#4b5045"),0.75)
		box(wall_node,c+Vector3.UP*0.16,Vector3(rect.size.x,0.32,rect.size.y),masonry)
		box(wall_node,c+Vector3.UP*0.35,Vector3(rect.size.x+0.025,0.06,rect.size.y),cap)
		for j in range(1,10):
			box(wall_node,c+Vector3(0,0.55,lerpf(-rect.size.y*0.5+0.16,rect.size.y*0.5-0.16,float(j)/10.0)),Vector3(0.045,0.36,0.027),iron)
		box(wall_node,c+Vector3.UP*0.73,Vector3(0.055,0.045,rect.size.y-0.20),iron)
	else:
		box(wall_node,c+Vector3.UP*0.25,Vector3(rect.size.x,0.50,rect.size.y),masonry)
		box(wall_node,c+Vector3.UP*0.63,Vector3(rect.size.x,0.26,rect.size.y),cap)
	for side in [-1.0,1.0]:
		box(wall_node,c+Vector3(0,0.38,side*(rect.size.y*0.5-0.13)),Vector3(rect.size.x,height,0.26),cap)
	batch(wall_node)
	var body:=StaticBody3D.new()
	body.name="ReferenceBoundarySolid"
	body.position=c+Vector3.UP*height*0.5
	var collision:=CollisionShape3D.new()
	var shape:=BoxShape3D.new()
	shape.size=Vector3(rect.size.x,height,rect.size.y)
	collision.shape=shape
	body.add_child(collision)
	chunk.add_child(body,true)
	var solids: Array=chunk.get_meta("town_solids",[])
	solids.append(rect)
	chunk.set_meta("town_solids",solids)

static func wire_service(chunk: Node3D) -> void:
	Tropical.service_wire(chunk)
