extends RefCounted
## Discrete furniture displacement (0.25m) and bounded cosmetic debris.
## No rigid-body simulation, loot generation or structural wall damage.
const STEP: float = 0.25
const MAX_OFFSET: int = 4
const MAX_HITS: int = 3
const IDS: Array[String] = ["chair","coffee_table","dining_table","loose_box","display_shelf","basement_box","upper_chair"]
var props: Dictionary = {}
var fixed: Array[Rect2] = []
var revision: int = 0

func register(id: String,node: MeshInstance3D,rect: Rect2,index: int) -> void:
	props[id] = {"node":node,"base":node.position,"rect":rect,"index":index,"offset":Vector2i.ZERO,"hits":0,"debris":null}

func seal(room) -> void:
	var indices: Dictionary = {}
	for entry in props.values(): indices[entry.index] = true
	for i in range(room.solid_footprints.size()):
		if not indices.has(i): fixed.append(room.solid_footprints[i])

func rect_at(entry: Dictionary,offset: Vector2i) -> Rect2:
	var original: Rect2 = entry.rect
	return Rect2(original.position+Vector2(offset)*STEP,original.size)

func live_rect(id: String) -> Rect2:
	return rect_at(props[id],props[id].offset)

func clear_position(room,id: String,offset: Vector2i,actors: Array[Vector2],proposed: Dictionary = {}) -> bool:
	if absi(offset.x)>MAX_OFFSET or absi(offset.y)>MAX_OFFSET: return false
	var rect: Rect2 = rect_at(props[id],offset)
	if rect.position.x < -room.room_width*0.5+0.12 or rect.end.x > room.room_width*0.5-0.12 or rect.position.y < -room.room_depth*0.5+0.16 or rect.end.y > room.room_depth*0.5-0.20: return false
	if rect.intersects(Rect2(-room.entrance_width*0.5-0.25,room.room_depth*0.5-1.25,room.entrance_width+0.50,1.25)): return false
	if room.stair_landing.is_finite() and rect.grow(0.42).has_point(room.stair_landing): return false
	for fixture_id in room.fixture_nodes:
		if fixture_id.begins_with("window_"): continue
		var fixture: Dictionary = room.fixture_nodes[fixture_id]
		var at: Vector3 = fixture.at
		if rect.intersects(Rect2(at.x-float(fixture.width)*0.5-0.10,at.z-0.48,float(fixture.width)+0.20,0.96)): return false
	for obstacle in fixed:
		if rect.intersects(obstacle): return false
	for other in props:
		if other==id: continue
		var entry: Dictionary = proposed.get(other,props[other])
		if int(entry.hits)>=MAX_HITS: continue
		if rect.intersects(rect_at(props[other],entry.offset)): return false
	for actor in actors:
		if rect.grow(0.37).has_point(actor): return false
	return true

func record(id: String) -> Dictionary:
	return {"offset":props[id].offset,"hits":props[id].hits}

func rebuild(room) -> void:
	room.solid_footprints.assign(fixed)
	for id in props:
		var entry: Dictionary = props[id]
		if int(entry.hits)<MAX_HITS: room.solid_footprints.append(live_rect(id))
	revision += 1

func apply(room,id: String,offset: Vector2i,hits: int) -> void:
	var entry: Dictionary = props[id]
	entry.offset = offset
	entry.hits = hits
	var node: MeshInstance3D = entry.node
	var at: Vector3 = entry.base+Vector3(offset.x,0,offset.y)*STEP
	node.position = at
	var broken: bool = hits>=MAX_HITS
	node.visible = not broken
	var body: StaticBody3D = node.get_child(0)
	var shape: CollisionShape3D = body.get_child(0)
	shape.set_deferred("disabled",broken)
	if broken and entry.debris==null:
		var debris := Node3D.new()
		debris.name = "BrokenFurniture"
		room.add_child(debris)
		for i in range(4):
			var shard := MeshInstance3D.new()
			var mesh := BoxMesh.new()
			mesh.size = Vector3(0.13+0.045*i,0.045,0.08+0.035*i)
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color("#65513c") if i%2==0 else Color("#95816b")
			mat.roughness = 1.0
			shard.mesh = mesh
			shard.material_override = mat
			shard.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			shard.position = Vector3(cos(i*2.4)*0.16,0.055,sin(i*2.4)*0.16)
			shard.rotation.y = i*1.7
			debris.add_child(shard)
		entry.debris = debris
	if entry.debris!=null:
		entry.debris.position = Vector3(at.x,0,at.z)
		entry.debris.visible = broken

func push(room,id: String,direction: Vector2,actors: Array[Vector2]) -> bool:
	if not props.has(id) or int(props[id].hits)>=MAX_HITS or direction.length_squared()<0.01: return false
	var step := Vector2i(int(signf(direction.x)),0) if absf(direction.x)>absf(direction.y) else Vector2i(0,int(signf(direction.y)))
	var offset: Vector2i = props[id].offset+step
	if not clear_position(room,id,offset,actors): return false
	apply(room,id,offset,props[id].hits)
	rebuild(room)
	return true

func strike(room,id: String) -> bool:
	if not props.has(id) or int(props[id].hits)>=MAX_HITS: return false
	apply(room,id,props[id].offset,int(props[id].hits)+1)
	rebuild(room)
	return true

func restore(room,records: Dictionary) -> bool:
	# Validate every final placement against the same complete snapshot before
	# moving anything. Invalid geometry never creates a blocking collider.
	var proposed: Dictionary = {}
	var nobody: Array[Vector2] = []
	for id in props: proposed[id] = records.get(id,record(id))
	for id in records:
		if not props.has(id): return false
	for id in proposed:
		var entry: Dictionary = proposed[id]
		if int(entry.hits)<MAX_HITS and entry.offset!=Vector2i.ZERO and not clear_position(room,id,entry.offset,nobody,proposed): return false
	for id in records: apply(room,id,records[id].offset,records[id].hits)
	if not records.is_empty(): rebuild(room)
	return true

func target(room,origin: Vector2,direction: Vector2,reach: float,include_windows: bool) -> String:
	if direction.length_squared()<0.01: return ""
	var axis: Vector2 = direction.normalized()
	# First obstruction wins; never target through a solid wall or closed door.
	for i in range(1,ceili(reach/0.05)+1):
		var point: Vector2 = origin+axis*minf(reach,float(i)*0.05)
		for id in room.fixture_nodes:
			var entry: Dictionary = room.fixture_nodes[id]
			var at: Vector3 = entry.at
			if absf(point.x-at.x)>float(entry.width)*0.5 or absf(point.y-at.z)>0.065: continue
			if entry.state in ["closed","barred"]:
				return id if include_windows and id.begins_with("window_") else ""
		if room.entrance_state in ["closed","barred"] and room.entrance_rect().has_point(point): return ""
		for obstacle in fixed:
			if obstacle.has_point(point): return ""
		for id in props:
			if int(props[id].hits)<MAX_HITS and live_rect(id).has_point(point): return id
	return ""
