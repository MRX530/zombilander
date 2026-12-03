extends RefCounted
## Small, non-solid remnants gathered beside roads, never in the lane.
const Grid = preload("res://scripts/open_world/core/chunk_coordinates.gd")
const Yard = preload("res://scripts/open_world/terrain/yard_dressing.gd")
const LIMIT: int = 24
static var material: StandardMaterial3D

static func layout(cell: Vector2i,data: Dictionary,roads,seed_value: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value,cell,0xa047])
	var origin := Vector2(cell)*Grid.CHUNK_SIZE
	for route in roads.describe(cell).routes:
		var axis: int = route.axis
		var corridor: int = floori(float(cell.x if axis==0 else cell.y)/4.0)
		for i in range(4):
			var along: float = (origin.y if axis==0 else origin.x)+4.0+i*8.0+rng.randf_range(-1.5,1.5)
			var side: float = -1.0 if rng.randf()<0.5 else 1.0
			for j in range(5):
				if result.size()>=LIMIT: return result
				var u: float = along+rng.randf_range(-1.1,1.1)
				var cross: float = roads.centerline(axis,corridor,u)+side*rng.randf_range(3.78,4.40)
				var p := Vector2(cross,u) if axis==0 else Vector2(u,cross)
				var distances: Vector2 = roads.distances_at(p.x,p.y)
				if minf(distances.x,distances.y)<3.75 or (distances.y if axis==0 else distances.x)<8.0: continue
				if cell.x==1 and absf(p.x-48.0)<2.0: continue
				if not Yard.clear_point(p,cell,data.buildings,[],[],0.48): continue
				var separated: bool = true
				for other in result:
					if p.distance_to(other.position)<0.38: separated = false
				if not separated: continue
				result.append({"position":p,"kind":rng.randi_range(0,2),"yaw":rng.randf_range(-PI,PI),"size":rng.randf_range(0.16,0.32)})
	return result

static func vertex(st: SurfaceTool,p: Vector2,lift: float,origin: Vector2,field,tint: Color) -> void:
	st.set_color(tint)
	st.set_normal(Vector3.UP)
	st.add_vertex(Vector3(p.x-origin.x,Yard.surface_height(field,p)+lift,p.y-origin.y))

static func decorate(chunk: Node3D,cell: Vector2i,data: Dictionary,field,roads) -> void:
	var records: Array[Dictionary] = layout(cell,data,roads,field.world_seed)
	chunk.set_meta("street_remnants",records)
	if records.is_empty(): return
	if material==null:
		material = StandardMaterial3D.new()
		material.vertex_color_use_as_albedo = true
		material.roughness = 0.96
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(material)
	var origin := Vector2(cell)*Grid.CHUNK_SIZE
	for record in records:
		var p: Vector2 = record.position
		var s: float = record.size
		var u: Vector2 = Vector2.RIGHT.rotated(record.yaw)*s*0.5
		var v: Vector2 = Vector2(-u.y,u.x)*0.63
		var tint: Color = [Color("#bcb39c"),Color("#87765c"),Color("#7e8981")][record.kind]
		var corners: Array[Vector2] = [p-u-v,p+u-v*0.72,p+u*0.7+v,p-u*0.86+v]
		# Folded paper, torn cardboard and broken masonry; sampled against terrain.
		var peak: float = 0.075 if record.kind!=2 else 0.20
		for i in range(4):
			vertex(st,corners[i],0.018,origin,field,tint.darkened(0.10))
			vertex(st,corners[(i+1)%4],0.018,origin,field,tint)
			vertex(st,p,peak,origin,field,tint.lightened(0.08))
		# Small raised fragments remain within the same tested remnant footprint.
		if record.kind==2:
			for j in range(3):
				var c: Vector2 = p+u*(j-1)*0.55
				vertex(st,c-u*0.23-v*0.35,0.025,origin,field,tint.darkened(0.22))
				vertex(st,c+u*0.23-v*0.35,0.025,origin,field,tint)
				vertex(st,c+v*0.40,0.11+0.03*j,origin,field,tint.lightened(0.15))
	var node := MeshInstance3D.new()
	node.name = "StreetRemnants"
	node.mesh = st.commit()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.set_meta("street_wear",true)
	chunk.add_child(node)
