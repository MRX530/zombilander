extends RefCounted
## One clipped, batched road-front access mesh per chunk. Render only;
## the same existing terrain remains the physical walking surface.
const Grade=preload("res://scripts/open_world/terrain/foundation_grade.gd")
const Grid=preload("res://scripts/open_world/core/chunk_coordinates.gd")
static var material:StandardMaterial3D

static func add(chunk:Node3D,cell:Vector2i,buildings:Array,field,node_name:String="UrbanRoadAccess",meta_key:String="urban_access_pieces")->void:
	var origin:Vector2=Vector2(cell)*Grid.CHUNK_SIZE
	var tile:=Rect2(origin,Vector2.ONE*Grid.CHUNK_SIZE)
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var records:Array[Dictionary]=[]
	for lot in buildings:
		if not lot.has("urban_access"):continue
		var rect:Rect2=lot.urban_access.intersection(tile)
		if not rect.has_area():continue
		records.append({"id":lot.id,"rect":rect})
		# Tessellation uses the terrain grid diagonal (matching C6).
		var nx:int=maxi(1,ceili(rect.size.x/0.5))
		var nz:int=maxi(1,ceili(rect.size.y/0.5))
		for x in range(nx):
			for z in range(nz):
				var a:Vector2=rect.position+rect.size*Vector2(float(x)/nx,float(z)/nz)
				var b:Vector2=rect.position+rect.size*Vector2(float(x+1)/nx,float(z+1)/nz)
				var u:=Vector2(b.x,a.y)
				var v:=Vector2(a.x,b.y)
				for p in [a,u,v,u,b,v]:
					st.set_normal(Vector3.UP)
					st.add_vertex(Vector3(p.x-origin.x,Grade.chunk_height(chunk,field,p)+0.025,p.y-origin.y))
	if records.is_empty():return
	if material==null:
		material=StandardMaterial3D.new()
		material.albedo_color=Color("#73736a")
		material.roughness=1.0
		material.cull_mode=BaseMaterial3D.CULL_DISABLED
	var node:=MeshInstance3D.new()
	node.name=node_name
	node.mesh=st.commit()
	node.material_override=material
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	chunk.add_child(node)
	chunk.set_meta(meta_key,records)

static func add_streets(chunk:Node3D,cell:Vector2i,streets:Array,field)->void:
	var strips:Array[Dictionary]=[]
	for street in streets:strips.append({"id":street.id,"urban_access":street.rect})
	add(chunk,cell,strips,field,"SecondaryStreet","secondary_street_pieces")

static func add_properties(chunk:Node3D,cell:Vector2i,world,field)->void:
	var strips:Array[Dictionary]=[]
	var seen:Dictionary={}
	var tile:=Rect2(Vector2(cell)*Grid.CHUNK_SIZE,Vector2.ONE*Grid.CHUNK_SIZE)
	for dx in range(-1,2):
		for dz in range(-1,2):
			var member:=cell+Vector2i(dx,dz)
			if world.profile!=null and not world.profile.contains(member):continue
			var data:Dictionary=world.active.get(member,{})
			if data.is_empty():data=world.generate(member)
			for rec in data.get("parcel_plan",{}).values():
				if rec.source=="approved" or seen.has(rec.id):continue
				seen[rec.id]=true
				for rect in rec.access:
					if tile.intersects(rect):strips.append({"id":rec.id,"urban_access":rect})
	add(chunk,cell,strips,field,"PropertyAccess","property_access_pieces")
