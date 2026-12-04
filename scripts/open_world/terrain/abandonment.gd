extends RefCounted
## Cosmetic damage: no collision, interaction or save-state changes.
const Photo = preload("res://scripts/open_world/terrain/photographic_surfaces.gd")
static var finish: StandardMaterial3D
static var roof_finish: StandardMaterial3D
static var roof_cache: Dictionary = {}

static func surface() -> SurfaceTool:
	if finish==null:
		finish = StandardMaterial3D.new()
		finish.vertex_color_use_as_albedo = true
		finish.cull_mode = BaseMaterial3D.CULL_DISABLED
		finish.roughness = 0.96
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(finish)
	return st

static func tri(st: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,tint: Color) -> void:
	var normal := (c-a).cross(b-a).normalized()
	if normal.length_squared()<0.01: return
	for p in [a,b,c]:
		st.set_normal(normal)
		st.set_color(tint)
		st.set_uv(Vector2(p.x,p.z)*0.85)
		st.add_vertex(p)

static func quad(st: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,d: Vector3,tint: Color) -> void:
	tri(st,a,b,c,tint)
	tri(st,a,c,d,tint)

static func board(st: SurfaceTool,center: Vector3,size: Vector3,angle: float,tint: Color) -> void:
	var corners: Array[Vector3] = []
	for z in [-1.0,1.0]:
		for y in [-1.0,1.0]:
			for x in [-1.0,1.0]:
				corners.append(center+Vector3(x*size.x,y*size.y,z*size.z).rotated(Vector3.BACK,angle)*0.5)
	for face in [[0,2,3,1],[4,5,7,6],[0,1,5,4],[2,6,7,3],[0,4,6,2],[1,3,7,5]]:
		quad(st,corners[face[0]],corners[face[1]],corners[face[2]],corners[face[3]],tint)

static func facade(detail: Node3D,profile: Dictionary,style: int) -> void:
	var st := surface()
	var z: float = profile.depth*0.5+0.105
	var w: float = profile.window_width
	var h: float = profile.window_height
	var x: float = float(profile.window_offset)*(-1.0 if style%2==0 else 1.0)
	var y: float = profile.window_y
	quad(st,Vector3(x-w*0.48,y-h*0.48,z),Vector3(x-w*0.48,y+h*0.48,z),Vector3(x+w*0.48,y+h*0.48,z),Vector3(x+w*0.48,y-h*0.48,z),Color("#252b27"))
	if style%3!=0:
		for i in range(3):
			board(st,Vector3(x,y+(i-1)*h*0.31,z+0.035),Vector3(w*1.12,h*0.23,0.045),[0.11,-0.09,0.16][i],Color("#927657").darkened(float(i)*0.09))
		board(st,Vector3(x,y,z+0.069),Vector3(w*1.12,0.085,0.035),-0.48,Color("#665343"))
	else:
		for side in [-1.0,1.0]:
			for i in range(3):
				var a := Vector3(x+side*w*0.47,y-h*0.46+i*h*0.30,z+0.009)
				tri(st,a,a+Vector3.UP*h*0.28,a+Vector3(-side*w*(0.14+0.05*i),h*0.12,0),Color("#6a8783").darkened(i*0.11))
	for side in [-1.0,1.0]:
		var wall: float = side*(profile.width*0.5+0.045)
		var at: float = profile.depth*(0.20 if style%2==0 else -0.21)
		var width: float = minf(profile.depth*0.23,1.45)
		var center := Vector3(wall,0.85,at)
		var outline: Array[Vector2] = [Vector2(-0.55,-0.40),Vector2(-0.48,0.28),Vector2(-0.18,0.43),Vector2(0.15,0.30),Vector2(0.54,0.12),Vector2(0.46,-0.38),Vector2(0.08,-0.50)]
		for i in range(outline.size()):
			var a: Vector2 = outline[i]
			var b: Vector2 = outline[(i+1)%outline.size()]
			tri(st,center,center+Vector3(0,a.y,a.x*width),center+Vector3(0,b.y,b.x*width),Color("#544a40"))
		for row in range(4):
			for col in range(4):
				var dz: float = (col-1.5)*width*0.19+float(row%2)*width*0.05
				var dy: float = (row-1.5)*0.15
				if absf(dz)>width*0.34 and row==3: continue
				var c := Vector3(wall+side*0.006,0.85+dy,at+dz)
				var u := Vector3(0,0,width*0.085)
				var v := Vector3(0,0.061,0)
				quad(st,c-u-v,c-u+v,c+u+v,c+u-v,Color("#986b53").darkened(0.10*posmod(style+row+col,4)))
	var node := MeshInstance3D.new()
	node.name = "AbandonedFacade"
	node.mesh = st.commit()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	detail.add_child(node)
	detail.set_meta("scene11_window_damage","shattered" if style%3==0 else "boarded")

static func roof_point(faces: PackedVector3Array,at: Vector2,top: float,lift: float) -> Vector3:
	var origin := Vector3(at.x,top,at.y)
	var best: float = -INF
	for i in range(0,faces.size(),3):
		var hit = Geometry3D.ray_intersects_triangle(origin,Vector3.DOWN,faces[i],faces[i+1],faces[i+2])
		if hit!=null: best = maxf(best,hit.y)
	return Vector3(at.x,best+lift,at.y)

static func roof_patch(roof: MeshInstance3D,id: String) -> void:
	var variant: int = posmod(hash(id),4)
	if variant==0: return
	var key: Array = [roof.mesh,roof.scale,variant]
	if not roof_cache.has(key):
		var aabb := roof.mesh.get_aabb()
		var faces := roof.mesh.get_faces()
		var st := surface()
		if roof_finish==null:
			roof_finish = finish.duplicate() as StandardMaterial3D
			roof_finish.albedo_texture = Photo.architecture_texture("metal","albedo")
		st.set_material(roof_finish)
		var center := Vector2(aabb.get_center().x,aabb.get_center().z)+Vector2(aabb.size.x*0.24*(1.0 if variant==1 else -1.0),aabb.size.z*0.14)
		var extent := Vector2(aabb.size.x*0.15,aabb.size.z*0.26)
		var points: Array[Vector3] = []
		for row in range(5):
			for col in range(4):
				var offset := Vector2((col/3.0*2.0-1.0)*extent.x,(row/4.0*2.0-1.0)*extent.y)
				if row==0 or row==4: offset.x += extent.x*0.09*sin(float(col+variant))
				points.append(roof_point(faces,center+offset,aabb.end.y+1.0,0.13/maxf(roof.scale.y,0.001)))
		for row in range(4):
			for col in range(3):
				var i: int = row*4+col
				var p: Array[Vector3] = [points[i],points[i+4],points[i+5],points[i+1]]
				if not p[0].is_finite() or not p[1].is_finite() or not p[2].is_finite() or not p[3].is_finite(): continue
				var tint := Color("#637673") if variant==1 else Color("#8b7052")
				quad(st,p[0],p[3],p[2],p[1],tint.lightened(0.009*posmod(col+row,3)))
		var mesh := st.commit()
		if mesh==null or mesh.get_surface_count()==0: return
		roof_cache[key] = mesh
	var node := MeshInstance3D.new()
	node.name = "RoofRepairPatch"
	node.mesh = roof_cache[key]
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	roof.add_child(node)
	roof.set_meta("scene11_roof_damage",variant)
