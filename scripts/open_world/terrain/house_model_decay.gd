extends Node3D
## Authored abandonment pass, exclusively on the green house. All dimensions
## are local metres; deterministic detail is batched by material.
const Art = preload("res://scripts/open_world/terrain/vegetation_art.gd")
const Grass = preload("res://scripts/open_world/terrain/natural_grass.gd")
const Weather = preload("res://shaders/house_model_weathering.gdshader")
const Yard = preload("res://scripts/open_world/terrain/yard_dressing.gd")
var house: Node3D
var lot: Dictionary
var field
var ground_at: Callable
var register_solid: Callable
var batches: Dictionary = {}
var materials: Dictionary = {}
var panels: MeshInstance3D
var opaque_zinc: ShaderMaterial
var faded_zinc: ShaderMaterial
var faded: bool = false
var clock: float = 0.0
var rng := RandomNumberGenerator.new()

func plain(key: String, tint: Color, texture_path: String = "", rough: float = 0.94) -> StandardMaterial3D:
	if materials.has(key): return materials[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.vertex_color_use_as_albedo = true
	m.roughness = rough
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if not texture_path.is_empty(): m.albedo_texture = load(texture_path)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	materials[key] = m
	return m

func batch(key: String, material: Material) -> SurfaceTool:
	if not batches.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_material(material)
		batches[key] = st
	return batches[key]

func tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, normal: Vector3, color: Color) -> void:
	if (c-a).cross(b-a).dot(normal)<0.0:
		var tmp := b; b=c; c=tmp
	for v in [a,b,c]:
		st.set_normal(normal)
		st.set_color(color)
		var uv := Vector2(v.x,v.z) if absf(normal.y)>0.5 else (Vector2(v.z,v.y) if absf(normal.x)>0.5 else Vector2(v.x,v.y))
		st.set_uv(uv*1.6)
		st.add_vertex(v)

func quad(st: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,d: Vector3,n: Vector3,tint: Color) -> void:
	tri(st,a,b,c,n,tint); tri(st,a,c,d,n,tint)

func block(st: SurfaceTool,p: Vector3,size: Vector3,tint: Color,rotation: Basis=Basis.IDENTITY) -> void:
	# Eight vertices and six faces; real thickness and directional surface shading.
	var v: Array[Vector3]=[]
	for z in [-1.0,1.0]:
		for y in [-1.0,1.0]:
			for x in [-1.0,1.0]: v.append(p+rotation*(Vector3(x,y,z)*size*0.5))
	var faces := [[0,2,3,1],[4,5,7,6],[0,4,6,2],[1,3,7,5],[0,1,5,4],[2,6,7,3]]
	var normals := [Vector3.FORWARD,Vector3.BACK,Vector3.LEFT,Vector3.RIGHT,Vector3.DOWN,Vector3.UP]
	for i in range(6):
		var f: Array=faces[i]
		quad(st,v[f[0]],v[f[1]],v[f[2]],v[f[3]],rotation*normals[i],tint*lerpf(0.85,1.05,float(i)/5.0))

func rod(st: SurfaceTool,a: Vector3,b: Vector3,r: float,tint: Color,sides: int=8) -> void:
	var axis := (b-a).normalized()
	var side := axis.cross(Vector3.UP).normalized()
	if side.length_squared()<0.1: side=Vector3.RIGHT
	var other := axis.cross(side).normalized()
	for i in range(sides):
		var x := (side*cos(TAU*i/sides)+other*sin(TAU*i/sides))
		var y := (side*cos(TAU*(i+1)/sides)+other*sin(TAU*(i+1)/sides))
		quad(st,a+x*r,b+x*r,b+y*r,a+y*r,(x+y).normalized(),tint)
		tri(st,a,a+x*r,a+y*r,-axis,tint.darkened(0.1))
		tri(st,b,b+y*r,b+x*r,axis,tint)

func level(x: float,z: float) -> float:
	return ground_at.call(house,lot,field,Vector3(x,0,z))

func finish_batches() -> void:
	for key in batches:
		var node := MeshInstance3D.new()
		node.name=key
		node.mesh=batches[key].commit()
		if node.mesh==null: node.free(); continue
		if key in ["RoofLitter","SoilPath","GrassEdge","RoofCracks"]: node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
	batches.clear()

func replace_window(architecture: Node3D) -> void:
	# Remove the old intact rear pane and horizontal louvres in just the
	# broken aperture. Preserve every frame, grille and other window.
	for node in architecture.find_children("*","MeshInstance3D",true,false):
		var name_value := str(node.name)
		if not (name_value.begins_with("11_") or name_value.begins_with("09_")): continue
		var old: Mesh=node.mesh
		var rebuilt := ArrayMesh.new()
		for s in range(old.get_surface_count()):
			var arr := old.surface_get_arrays(s)
			var verts: PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
			var indices: PackedInt32Array=arr[Mesh.ARRAY_INDEX]
			if indices.is_empty():
				for i in range(verts.size()): indices.append(i)
			var kept := PackedInt32Array()
			for i in range(0,indices.size(),3):
				var c := (verts[indices[i]]+verts[indices[i+1]]+verts[indices[i+2]])/3.0
				var inside := absf(c.x+1.55)<0.68 and c.y>1.22 and c.y<2.05
				var pane := name_value.begins_with("11_") and absf(c.z+3.83)<0.07
				var slat := name_value.begins_with("09_") and absf(c.z+3.905)<0.055
				if inside and (pane or slat): continue
				kept.append(indices[i]);kept.append(indices[i+1]);kept.append(indices[i+2])
			arr[Mesh.ARRAY_INDEX]=kept
			rebuilt.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
			rebuilt.surface_set_material(s,old.surface_get_material(s))
		var overrides: Array[Material]=[]
		for s in range(old.get_surface_count()): overrides.append(node.get_surface_override_material(s))
		node.mesh=rebuilt
		for s in range(overrides.size()):
			if overrides[s]!=null:node.set_surface_override_material(s,overrides[s])
	var recess:=batch("WindowRecess",plain("shadow",Color("#272d29")))
	block(recess,Vector3(-1.55,1.64,-3.70),Vector3(1.27,0.74,0.035),Color.WHITE)
	var glass:=batch("GlassShards",plain("glass",Color("#788d8b"),"",0.22))
	# Jagged pieces with thickness at the frame, not a painted broken pattern.
	var z: float=-3.95
	for edge in [[Vector2(-2.16,1.30),Vector2(-1.92,1.30),Vector2(-2.07,1.65)],[Vector2(-2.16,1.95),Vector2(-1.78,1.95),Vector2(-1.93,1.70)],[Vector2(-0.94,1.30),Vector2(-1.28,1.30),Vector2(-1.07,1.56)],[Vector2(-0.94,1.95),Vector2(-1.18,1.95),Vector2(-1.00,1.65)]]:
		var a:=Vector3(edge[0].x,edge[0].y,z);var b:=Vector3(edge[1].x,edge[1].y,z);var c:=Vector3(edge[2].x,edge[2].y,z)
		tri(glass,a,b,c,Vector3.FORWARD,Color("#c8d0c2"))
		tri(glass,a+Vector3.BACK*0.009,c+Vector3.BACK*0.009,b+Vector3.BACK*0.009,Vector3.BACK,Color.WHITE)
		quad(glass,a,b,b+Vector3.BACK*0.009,a+Vector3.BACK*0.009,Vector3.UP,Color("#c3d0cb"))
	var wood:=batch("BoardedWindow",plain("wood",Color("#8b7a62"),"res://assets/textures/terrain_cc0/wood_planks/albedo.jpg"))
	var nails:=batch("Hardware",plain("rust",Color("#805a40")))
	for i in range(4):
		var p:=Vector3(1.55+rng.randf_range(-0.035,0.035),1.20+i*0.205,-4.155-i%2*0.012)
		var tilt:=Basis(Vector3.BACK,[-0.08,0.06,-0.04,0.10][i])
		block(wood,p,Vector3(1.38,0.165,0.052),Color.WHITE* rng.randf_range(0.78,1.12),tilt)
		for side in [-1.0,1.0]: rod(nails,p+tilt*Vector3(side*0.54,0,-0.03),p+tilt*Vector3(side*0.54,0,-0.039),0.018,Color("#564b3a"),6)

func zinc_finish(architecture: Node3D) -> void:
	for node in architecture.find_children("*","MeshInstance3D",true,false):
		if str(node.name).begins_with("06_"): node.hide()
	# Split the original intact roof into separate corrugated segments, including
	# a hanging outer half-sheet. Each section has a continuous thick underside.
	var st := SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for piece in [[-2.04,-0.72],[-0.70,0.68],[0.70,2.04]]:
		var n:int=24
		for i in range(n):
			var z0:float=lerpf(piece[0],piece[1],float(i)/n);var z1:float=lerpf(piece[0],piece[1],float(i+1)/n)
			var wave0:float=0.022*(1.0+cos(float(i)*PI));var wave1:float=0.022*(1.0+cos(float(i+1)*PI))
			for j in range(3):
				var x0:float=lerpf(-2.92,-4.40,float(j)/3);var x1:float=lerpf(-2.92,-4.40,float(j+1)/3)
				# Outer third of the near panel is torn away; hanging piece bends
				# from the remaining sheet, leaving a physical gap beside it.
				var torn:bool=piece[0]<-1.0
				var d0:float=(0.0 if j<2 else 0.07) if torn else 0.0
				var d1:float=(0.0 if j<1 else (0.07 if j==1 else 0.57+0.10*sin(z0*9.0))) if torn else 0.0
				if torn and j==2 and i>17:continue
				var a:=Vector3(x0,2.46-(absf(x0)-2.92)*0.25+wave0-d0,z0)
				var b:=Vector3(x1,2.46-(absf(x1)-2.92)*0.25+wave0-d1,z0)
				var c:=Vector3(x1,2.46-(absf(x1)-2.92)*0.25+wave1-d1,z1)
				var d:=Vector3(x0,2.46-(absf(x0)-2.92)*0.25+wave1-d0,z1)
				var normal:Vector3=(b-a).cross(c-a).normalized()
				if normal.y<0:normal=-normal
				quad(st,a,b,c,d,normal,Color.WHITE)
				var down:=Vector3.DOWN*0.026
				quad(st,a+down,d+down,c+down,b+down,-normal,Color("#b8b6a9"))
				if j==2 or (torn and i>17 and j==1):quad(st,b,c,c+down,b+down,Vector3.LEFT,Color("#9d8b75"))
				if i==0 or i==n-1:quad(st,a,b,b+down,a+down,Vector3.FORWARD if i==0 else Vector3.BACK,Color.WHITE)
	opaque_zinc=ShaderMaterial.new();opaque_zinc.shader=Weather
	opaque_zinc.set_shader_parameter("photograph",load("res://assets/models/house_model/zinc.jpg"))
	opaque_zinc.set_shader_parameter("detail_normal",load("res://assets/models/house_model/zinc_normal.jpg"))
	opaque_zinc.set_shader_parameter("paint",Color("#99978b"));opaque_zinc.set_shader_parameter("mode",3.0)
	var transparent_shader := Shader.new()
	transparent_shader.code=Weather.code.replace("SPECULAR=0.16;","SPECULAR=0.16; ALPHA=0.36;")
	faded_zinc=ShaderMaterial.new();faded_zinc.shader=transparent_shader
	for key in ["photograph","detail_normal","paint","mode"]: faded_zinc.set_shader_parameter(key,opaque_zinc.get_shader_parameter(key))
	panels=MeshInstance3D.new();panels.name="DamagedGallery";panels.mesh=st.commit();panels.material_override=opaque_zinc
	add_child(panels)

func set_gallery_actor(actor: Vector3) -> void:
	if not is_instance_valid(panels) or not is_inside_tree():return
	var p:=to_local(actor)
	var under:bool=p.x>-4.54 and p.x<-2.90 and absf(p.z)<2.10 and p.y<1.6
	if under==faded:return
	faded=under
	panels.material_override=faded_zinc if faded else opaque_zinc
	panels.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if faded else GeometryInstance3D.SHADOW_CASTING_SETTING_ON

func _process(delta: float) -> void:
	clock+=delta
	if clock<0.075:return
	clock=0.0
	if not is_instance_valid(house):return
	var world_scene:Node=house.get_parent().get_parent().get_parent()
	var actor=world_scene.get("player")
	if is_instance_valid(actor):set_gallery_actor(actor.global_position)

func roof() -> void:
	var leaves:=batch("RoofLitter",plain("leaves",Color.WHITE))
	var stone:=batch("RoofDebris",plain("concrete",Color("#b0a28a"),"res://assets/models/house_model/concrete.jpg"))
	var metal:=batch("RoofPipes",plain("pipe",Color("#8a7962")))
	var cracks:=batch("RoofCracks",plain("cracks",Color("#55554c")))
	for cluster in [Vector2(2.45,-3.48),Vector2(2.7,-0.8),Vector2(-2.51,3.10),Vector2(-0.2,-3.60)]:
		for i in range(65):
			var p:=Vector3(clampf(cluster.x+rng.randfn(0.0,0.25),-2.78,2.78),2.886+rng.randf_range(0.0,0.017),clampf(cluster.y+rng.randfn(0.0,0.43),-3.78,3.78))
			var dir:=Vector3.FORWARD.rotated(Vector3.UP,rng.randf_range(0,TAU))*rng.randf_range(0.045,0.14)
			var side:=dir.cross(Vector3.UP)*0.30
			var tint:=Color("#9d8152").lerp(Color("#554c33"),rng.randf())
			tri(leaves,p-dir,p+side,p+dir+Vector3.UP*0.018,Vector3.UP,tint)
			tri(leaves,p-dir,p+dir+Vector3.UP*0.018,p-side,Vector3.UP,tint.darkened(0.12))
	for i in range(7):
		var p:=Vector3(2.3+rng.randf_range(-0.30,0.3),2.92,-2.6+rng.randf_range(-0.55,0.55))
		block(stone,p,Vector3(rng.randf_range(0.08,0.22),0.09,rng.randf_range(0.09,0.19)),Color.WHITE*rng.randf_range(.68,1.0),Basis(Vector3.UP,rng.randf()*TAU))
	for start in [Vector2(-0.42,2.9),Vector2(2.58,0.82),Vector2(-2.75,-1.28)]:
		var p:Vector2=start
		for i in range(12):
			var q:Vector2=p+Vector2(rng.randf_range(-.18,.18),-0.23)
			if absf(q.x)>2.86 or absf(q.y)>3.8:break
			var a:=Vector3(p.x,2.876,p.y);var b:=Vector3(q.x,2.876,q.y);var s:Vector3=(b-a).cross(Vector3.UP).normalized()*rng.randf_range(.012,.022)
			quad(cracks,a-s,b-s,b+s,a+s,Vector3.UP,Color.WHITE)
			if i%4==2:
				var e:=b+Vector3(rng.randf_range(.16,.38),0,-.18)
				quad(cracks,b-s*.55,e-s*.25,e+s*.25,b+s*.55,Vector3.UP,Color.WHITE)
			p=q
	var route: Array[Vector3]=[Vector3(-1.78,2.98,-3.67),Vector3(-1.78,3.04,-3.58),Vector3(-0.65,3.04,-3.58),Vector3(-0.65,3.04,-2.9),Vector3(1.7,3.04,-2.9),Vector3(1.7,3.39,-2.9)]
	for i in range(route.size()-1):rod(metal,route[i],route[i+1],0.036,Color.WHITE,10)
	for x in [-0.4,0.6,1.55]:block(stone,Vector3(x,2.93,-2.9),Vector3(.16,.11,.18),Color.WHITE)
	block(stone,Vector3(1.7,2.96,-2.9),Vector3(.34,.16,.33),Color.WHITE)
	rod(metal,Vector3(1.7,3.39,-2.9),Vector3(1.7,3.39,-2.67),.045,Color.WHITE,10)

func soil_strip(a: Vector2,b: Vector2,width: float) -> void:
	var st:=batch("SoilPath",plain("soil",Color("#a29679"),"res://assets/textures/terrain_cc0/ground/albedo.jpg"))
	var d:=a.direction_to(b);var side:=Vector2(-d.y,d.x)
	var count:=maxi(2,ceili(a.distance_to(b)/0.26))
	for i in range(count):
		var u:=a.lerp(b,float(i)/count);var v:=a.lerp(b,float(i+1)/count)
		var w:=width*(0.87+0.10*sin(float(i)*1.5));var w2:=width*(0.87+0.1*sin(float(i+1)*1.5))
		var p:=u-side*w;var q:=u+side*w;var r:=v+side*w2;var t:=v-side*w2
		quad(st,Vector3(p.x,level(p.x,p.y)+.022,p.y),Vector3(q.x,level(q.x,q.y)+.022,q.y),Vector3(r.x,level(r.x,r.y)+.022,r.y),Vector3(t.x,level(t.x,t.y)+.022,t.y),Vector3.UP,Color.WHITE*rng.randf_range(.84,1.0))

func grass_edge(points: Array[Vector2]) -> void:
	var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.use_colors=true;mm.use_custom_data=true;mm.mesh=Grass.surface(true);mm.instance_count=points.size()
	for i in range(points.size()):
		var p:=points[i];var scale_value:=Vector3(rng.randf_range(.55,.94),rng.randf_range(1.5,2.65),rng.randf_range(.55,.94))
		mm.set_instance_transform(i,Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(scale_value),Vector3(p.x,level(p.x,p.y)+.012,p.y)))
		mm.set_instance_color(i,Color("#c3bda1").lerp(Color.WHITE,rng.randf()))
		mm.set_instance_custom_data(i,Color(.82,rng.randf(),0,1))
	var node:=MultiMeshInstance3D.new();node.name="WallWeeds";node.multimesh=mm;node.material_override=Grass.grass_material();node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(node)

func boundary_segment(a: Vector2,b: Vector2) -> void:
	# Avoid pre-existing obstacles, doors and roads. Real collision follows
	# the same local span; the navigation AABB is registered once per segment.
	var center:Vector2=(a+b)*.5
	var delta:Vector2=b-a
	var width:float=delta.length()
	var size:=Vector2(width,.18) if absf(delta.x)>absf(delta.y) else Vector2(.18,width)
	var rotated:Vector3=house.basis*Vector3(center.x,0,center.y)
	var at:Vector2=lot.position+Vector2(rotated.x,rotated.z)
	var yaw:float=house.rotation.y
	var expanded:=Vector2(absf(cos(yaw))*size.x+absf(sin(yaw))*size.y,absf(sin(yaw))*size.x+absf(cos(yaw))*size.y)
	var rect:=Rect2(at-expanded*.5,expanded)
	for existing in house.get_parent().get_meta("town_solids",[]):
		if rect.grow(.05).intersects(existing):return
	var st:=batch("BoundaryMasonry",plain("boundary",Color("#c4bbaa"),"res://assets/models/house_model/cream.jpg"))
	var cap:=batch("BoundaryCaps",plain("cap",Color("#d4c9b0"),"res://assets/models/house_model/cream.jpg"))
	var h:float=0.66
	var bottom:float=minf(level(a.x,a.y),level(b.x,b.y))-.04
	var top:float=maxf(level(a.x,a.y),level(b.x,b.y))+h
	block(st,Vector3(center.x,(top+bottom)*.5,center.y),Vector3(size.x,top-bottom,size.y),Color.WHITE)
	block(cap,Vector3(center.x,top+.026,center.y),Vector3(size.x+.05,.07,size.y+.05),Color.WHITE)
	for p in [a,b]:block(cap,Vector3(p.x,(top+bottom)*.5+.045,p.y),Vector3(.25,top-bottom+.09,.25),Color.WHITE)
	var body:=StaticBody3D.new();body.name="PropertyBoundary";body.position=Vector3(center.x,(top+bottom)*.5,center.y);body.set_meta("house_boundary",true)
	var shape:=BoxShape3D.new();shape.size=Vector3(size.x,top-bottom,size.y)
	var col:=CollisionShape3D.new();col.shape=shape;col.set_meta("house_boundary",true);body.add_child(col);add_child(body,true)
	register_solid.call(house,lot,Vector3(center.x,0,center.y),size)

func yard_details(model:Node3D) -> void:
	var weeds:Array[Vector2]=[]
	for i in range(21):
		var x:float=-2.9+float(i)*.28
		weeds.append(Vector2(x,-4.28-rng.randf_range(.03,.27)))
		if i%3!=0 and absf(x)>0.85:weeds.append(Vector2(x,4.25+rng.randf_range(.0,.20)))
	for i in range(22):
		var z:float=-3.9+float(i)*.35
		weeds.append(Vector2(3.28+rng.randf_range(.0,.20),z))
		if absf(z)>2.10:weeds.append(Vector2(-3.26-rng.randf_range(.0,.16),z))
	# Rear garden boundary and side return, keeping a generous rear access
	# and the original street-facing entrance unobstructed.
	for seg in [[Vector2(-2.45,-5.50),Vector2(0.65,-5.50)],[Vector2(.85,-5.50),Vector2(3.85,-5.50)],[Vector2(4.8,-5.0),Vector2(4.8,-1.7)],[Vector2(4.8,-1.5),Vector2(4.8,1.8)],[Vector2(4.8,2.0),Vector2(4.8,4.55)],[Vector2(-5.35,-5.5),Vector2(-4.85,-5.5)],[Vector2(-5.35,-5.3),Vector2(-5.35,-3.1)]]:
		boundary_segment(seg[0],seg[1])
		for i in range(8):
			var p:Vector2=seg[0].lerp(seg[1],(float(i)+.5)/8.0)
			p+=Vector2(-.23, .23);weeds.append(p)
	# Foundation dirt and real local footpath to the existing door.
	soil_strip(Vector2(-2.75,-4.20),Vector2(2.75,-4.20),.29)
	soil_strip(Vector2(3.13,-3.78),Vector2(3.13,3.80),.25)
	soil_strip(Vector2(0,4.12),Vector2(0,5.08),.64)
	soil_strip(Vector2(-4.0,-5.6),Vector2(-4.0,-2.22),.65)
	# Weathered stepping slabs rise only a few centimetres above the terrain.
	var paving:=batch("PathPavers",plain("pavers",Color("#bcb39f"),"res://assets/models/house_model/cream.jpg"))
	for i in range(7):
		var z:float=-5.40+i*.45
		for side in [-1.0,1.0]:
			var x:float=-4.0+side*.24+rng.randf_range(-.045,.045)
			block(paving,Vector3(x,level(x,z)+.032,z),Vector3(.43,.06,.40),Color.WHITE*rng.randf_range(.78,1.0),Basis(Vector3.UP,rng.randf_range(-.06,.06)))
	for i in range(26):
		var x:float=-2.86+float(i)*.218
		weeds.append(Vector2(x,-4.52+rng.randf_range(-.08,.12)))
	grass_edge(weeds)
	# Rooted vine climbs the camera-facing corner, with branches and leaves.
	var vine:=batch("ClimbingVine",Art.mesh_for("tree").surface_get_material(0))
	var stems:=batch("VineStems",plain("stem",Color("#635d40")))
	var base:=Vector3(-3.075,level(-3.075,-4.10),-4.10)
	var previous:=base
	for i in range(25):
		var p:=Vector3(-3.08+0.06*sin(float(i)*.9),lerpf(base.y,3.40,float(i+1)/25.0),-4.09+0.06*cos(float(i)*.71))
		rod(stems,previous,p,0.011,Color.WHITE,5);previous=p
		for j in range(5):
			var dir:=Vector3(rng.randf_range(-.36,.15),rng.randf_range(-.18,.22),rng.randf_range(-.31,-.02))
			Art.spray(vine,p+dir*.3,dir, rng.randf_range(.22,.36),.10,Color("#647148").lerp(Color("#84935b"),rng.randf()),rng,Vector3(-0.5,.4,-.7).normalized())
	# Baggage abandoned against the side wall, clear of the original door and
	# the central gallery circulation lane. Distinct cases, handles, trim, latches.
	var luggage:=batch("Suitcases",plain("leather",Color.WHITE))
	var fittings:=batch("CaseFittings",plain("fittings",Color("#a18e6b")))
	for spec in [[Vector2(-3.54,-2.86),Vector3(.50,.73,.65),Color("#635445"),-.16],[Vector2(-4.07,-2.91),Vector3(.43,.55,.55),Color("#676957"),.24]]:
		var p:Vector2=spec[0];var size:Vector3=spec[1];var at:=Vector3(p.x,level(p.x,p.y)+size.y*.5,p.y);var rot:=Basis(Vector3.UP,spec[3]);var tint:Color=spec[2]
		block(luggage,at,size,tint,rot)
		for s in [-1.0,1.0]:
			block(fittings,at+rot*Vector3(s*size.x*.32,0,-size.z*.505),Vector3(.032,size.y,.013),Color("#6b604b"),rot)
			block(fittings,at+rot*Vector3(s*size.x*.25,size.y*.10,-size.z*.515),Vector3(.08,.065,.028),Color.WHITE,rot)
		rod(fittings,at+rot*Vector3(-.10,size.y*.5+.04,0),at+rot*Vector3(.10,size.y*.5+.04,0),.025,Color("#675945"),8)
		for s in [-1.0,1.0]:rod(fittings,at+rot*Vector3(s*.10,size.y*.5,0),at+rot*Vector3(s*.10,size.y*.5+.04,0),.019,Color("#675945"),6)
	# Overturned chair reuses the existing authored CC0 model and collider.
	var chair:Node3D=model.get_node("ChairAnchor/Chair")
	chair.rotation=Vector3(0.06,-0.42,1.48);chair.position.y=.29;chair.scale=Vector3.ONE*.88
	var boards:=batch("IncompleteBarricade",plain("wood",Color("#8b7a62"),"res://assets/textures/terrain_cc0/wood_planks/albedo.jpg"))
	var steel:=batch("BrokenGate",plain("rust",Color("#805a40")))
	var anchor:=Vector3(-2.44,level(-2.44,-5.45),-5.45)
	# Bent gate leaf is folded back along the boundary, NOT across the opening.
	var gate_end:=anchor+Vector3(-.87,.0,.30)
	for h in [.13,.80]:rod(steel,anchor+Vector3.UP*h,gate_end+Vector3.UP*(h-.11),.023,Color("#4d493c"),6)
	for i in range(6):
		var p:=anchor.lerp(gate_end,float(i)/5.0)
		rod(steel,p+Vector3.UP*.13,p+Vector3(rng.randf_range(-.035,.06),.83-float(i)*.021,.045),.016,Color.WHITE,6)
	for i in range(4):
		var z:float=-2.78+i*.15
		var p:=Vector3(-3.38,level(-3.38,z)+.44,z)
		block(boards,p,Vector3(.062,.84,.13),Color.WHITE*rng.randf_range(.75,1.0),Basis(Vector3.BACK,.22+i*.025))

func build(parent_house:Node3D,record:Dictionary,height_field,ground_fn:Callable,solid_fn:Callable) -> void:
	house=parent_house;lot=record;field=height_field;ground_at=ground_fn;register_solid=solid_fn
	rng.seed=194123
	var model:Node3D=get_parent()
	var architecture:Node3D=model.get_node("Architecture")
	replace_window(architecture);zinc_finish(architecture);roof();yard_details(model);finish_batches()
