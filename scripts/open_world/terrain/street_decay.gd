extends RefCounted
## Seeded, shallow visual distress on asphalt and gravel. No physics or loot.
const Grid = preload("res://scripts/open_world/core/chunk_coordinates.gd")
const Yard = preload("res://scripts/open_world/terrain/yard_dressing.gd")
const LIMIT: int = 12
const SIDES: int = 10
static var material: ShaderMaterial

static func layout(cell: Vector2i,roads,seed_value: int) -> Array[Dictionary]:
	var records: Array[Dictionary] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value,cell,0x24a19])
	var origin := Vector2(cell)*Grid.CHUNK_SIZE
	for route in roads.describe(cell).routes:
		var axis: int = route.axis
		var corridor: int = floori(float(cell.x if axis==0 else cell.y)/4.0)
		for i in range(6):
			var along: float = (origin.y if axis==0 else origin.x)+3.0+i*5.2+rng.randf_range(-0.65,0.65)
			var side: float = -1.0 if rng.randf()<0.5 else 1.0
			var kind: int = rng.randi_range(0,2)
			var offset: float = (rng.randf_range(1.20,1.85) if kind<2 else rng.randf_range(3.25,3.55))*side
			var cross: float = roads.centerline(axis,corridor,along)+offset
			var p := Vector2(cross,along) if axis==0 else Vector2(along,cross)
			var radius: Vector2 = Vector2(rng.randf_range(0.28,0.46),rng.randf_range(0.45,0.86))
			var extent: Vector2 = radius if axis==0 else Vector2(radius.y,radius.x)
			var corners := PackedVector2Array([p-extent,p+extent,p+Vector2(-extent.x,extent.y),p+Vector2(extent.x,-extent.y)])
			var safe: bool = true
			for q in corners:
				var d: Vector2 = roads.distances_at(q.x,q.y)
				var cross_dist: float = d.x if axis==0 else d.y
				var other: float = d.y if axis==0 else d.x
				if other<7.0 or cross_dist<0.55 or cross_dist>4.12: safe = false
				if not Rect2(origin+Vector2.ONE*0.10,Vector2.ONE*(Grid.CHUNK_SIZE-0.20)).has_point(q): safe = false
				if cell.x==1 and absf(q.x-48.0)<2.15: safe = false
			if not safe: continue
			var shape := PackedVector2Array()
			for j in range(SIDES):
				var angle: float = TAU*float(j)/SIDES
				shape.append(Vector2.from_angle(angle)*extent*rng.randf_range(0.62,1.0))
			records.append({"position":p,"kind":kind,"extent":extent,"outline":shape})
			if records.size()>=LIMIT: return records
	return records

static func emit(st: SurfaceTool,p: Vector2,uv: Vector2,origin: Vector2,field,kind: int) -> void:
	st.set_uv(uv)
	st.set_color(Color(float(kind)*0.5,0,0,1))
	st.set_normal(Vector3.UP)
	st.add_vertex(Vector3(p.x-origin.x,Yard.surface_height(field,p)+0.034,p.y-origin.y))

static func decorate(chunk: Node3D,cell: Vector2i,field,roads) -> void:
	var records: Array[Dictionary] = layout(cell,roads,field.world_seed)
	chunk.set_meta("scene24_decay",records)
	if records.is_empty(): return
	if material==null:
		material = ShaderMaterial.new()
		material.shader = preload("res://shaders/street_decay.gdshader")
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(material)
	var origin := Vector2(cell)*Grid.CHUNK_SIZE
	for r in records:
		for i in range(SIDES):
			var a: Vector2 = r.outline[i]
			var b: Vector2 = r.outline[(i+1)%SIDES]
			emit(st,r.position,Vector2.ZERO,origin,field,r.kind)
			emit(st,r.position+a,Vector2.from_angle(TAU*float(i)/SIDES),origin,field,r.kind)
			emit(st,r.position+b,Vector2.from_angle(TAU*float(i+1)/SIDES),origin,field,r.kind)
	var node := MeshInstance3D.new()
	node.name = "LocalizedStreetDecay"
	# The pilot uses integrated road wear instead of raised oval decals.
	if cell in [Vector2i(-1,0),Vector2i(0,0)]: node.visible=false
	node.mesh = st.commit()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	chunk.add_child(node)
