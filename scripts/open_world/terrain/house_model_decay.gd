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

func block(st: SurfaceTool,p: Vector3,size: Vector3,tint: Color,block_rotation: Basis=Basis.IDENTITY) -> void:
	# Eight vertices and six faces; real thickness and directional surface shading.
	var v: Array[Vector3]=[]
	for z in [-1.0,1.0]:
		for y in [-1.0,1.0]:
			for x in [-1.0,1.0]: v.append(p+block_rotation*(Vector3(x,y,z)*size*0.5))
	var faces := [[0,2,3,1],[4,5,7,6],[0,4,6,2],[1,3,7,5],[0,1,5,4],[2,6,7,3]]
	var normals := [Vector3.FORWARD,Vector3.BACK,Vector3.LEFT,Vector3.RIGHT,Vector3.DOWN,Vector3.UP]
	for i in range(6):
		var f: Array=faces[i]
		quad(st,v[f[0]],v[f[1]],v[f[2]],v[f[3]],block_rotation*normals[i],tint*lerpf(0.85,1.05,float(i)/5.0))

# Rounded fabric case: three bevelled perimeter rings, two broad faces.
# Dimensions are in metres; the silhouette is genuinely curved in 3D.
func case_shell(st: SurfaceTool,at: Vector3,size: Vector3,rot: Basis,tint: Color) -> void:
	var rings: Array[PackedVector3Array]=[]
	var half: Vector3=size*.5
	for layer in range(4):
		var inset:float=.025 if layer==0 or layer==3 else 0.0
		var depth:float=[-half.z,-half.z+.035,half.z-.035,half.z][layer]
		var radius:float=.065-inset*.5
		var ring:=PackedVector3Array()
		for corner in range(4):
			var angle:float=corner*PI*.5
			var c:=Vector2(cos(angle+PI*.25),sin(angle+PI*.25)).sign()
			var center:=c*Vector2(half.x-inset-radius,half.y-inset-radius)
			for j in range(4):
				var a:float=angle+float(j)*PI/6.0
				var q:Vector2=center+Vector2.from_angle(a)*radius
				ring.append(at+rot*Vector3(q.x,q.y,depth))
		rings.append(ring)
	for layer in range(3):
		for i in range(16):
			var j:int=(i+1)%16
			var a:Vector3=rings[layer][i];var b:Vector3=rings[layer][j]
			var c:Vector3=rings[layer+1][j];var e:Vector3=rings[layer+1][i]
			var n:Vector3=(c-a).cross(b-a).normalized()
			if n.dot((a+b+c+e)*.25-at)<0:n=-n
			quad(st,a,b,c,e,n,tint*lerpf(.79,1.04,float(layer)/2.0))
	for layer in [0,3]:
		var n:Vector3=rot*(Vector3.FORWARD if layer==0 else Vector3.BACK)
		var center:Vector3=at+rot*Vector3(0,0,-half.z if layer==0 else half.z)
		for i in range(16):
			tri(st,center,rings[layer][i],rings[layer][(i+1)%16],n,tint)
	# Contrasting zipper follows the actual rounded perimeter.
	var seam:=batch("CaseZippers",plain("zipper",Color("#4b4638")))
	for i in range(16):
		var a:Vector3=rings[1][i];var b:Vector3=rings[1][(i+1)%16]
		rod(seam,a,b,.009,Color.WHITE,4)

# Irregular fracture faces instead of miniature perfect cubes.
func broken_stone(st: SurfaceTool,at: Vector3,size: Vector3,tint: Color) -> void:
	var angle:float=rng.randf()*TAU
	var lower:=PackedVector3Array();var upper:=PackedVector3Array()
	for i in range(6):
		var az:float=angle+float(i)*TAU/6.0
		var r:float=rng.randf_range(.78,1.15)
		var p:=Vector3(cos(az)*size.x*.5*r,0,sin(az)*size.z*.5*r)
		lower.append(at+p)
		upper.append(at+p*rng.randf_range(.46,.86)+Vector3.UP*size.y*rng.randf_range(.48,1.0))
	var top:Vector3=at+Vector3(size.x*.08,size.y*.82,-size.z*.08)
	for i in range(6):
		var j:int=(i+1)%6
		var n:Vector3=(lower[i]-at).normalized()
		var tone:Color=tint*rng.randf_range(.78,1.12)
		quad(st,lower[i],lower[j],upper[j],upper[i],n,tone)
		tri(st,top,upper[i],upper[j],Vector3.UP,tone.lightened(.10))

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
	opaque_zinc.set_shader_parameter("paint",Color("#78786b"));opaque_zinc.set_shader_parameter("mode",3.0)
	var transparent_shader := Shader.new()
	transparent_shader.code=Weather.code.replace("SPECULAR=0.16;","SPECULAR=0.16; ALPHA=0.47;")
	faded_zinc=ShaderMaterial.new();faded_zinc.shader=transparent_shader
	for key in ["photograph","detail_normal","paint","mode"]: faded_zinc.set_shader_parameter(key,opaque_zinc.get_shader_parameter(key))
	panels=MeshInstance3D.new();panels.name="DamagedGallery";panels.mesh=st.commit();panels.material_override=opaque_zinc
	add_child(panels)
	# The torn-off sheet rests against the gallery post. Its base is on
	# the real pavement and its irregular upper edge bears on the column.
	var fallen:=batch("FallenZincSheet",opaque_zinc)
	var base_z:float=-1.65
	for j in range(16):
		var z0:float=base_z-.34+float(j)*.68/16.0
		var z1:float=base_z-.34+float(j+1)*.68/16.0
		var ridge0:float=.018*(1.0+cos(float(j)*PI))
		var ridge1:float=.018*(1.0+cos(float(j+1)*PI))
		var floor0:float=level(-4.58,z0)+.107
		var floor1:float=level(-4.58,z1)+.107
		var a:=Vector3(-4.58+ridge0*.45,floor0+ridge0,z0)
		var b:=Vector3(-4.23+ridge0*.45,level(-4.23,z0)+.71+.04*sin(float(j)*1.6)+ridge0,z0)
		var c:=Vector3(-4.23+ridge1*.45,level(-4.23,z1)+.71+.04*sin(float(j+1)*1.6)+ridge1,z1)
		var d:=Vector3(-4.58+ridge1*.45,floor1+ridge1,z1)
		var normal:Vector3=(b-a).cross(c-a).normalized()
		if normal.y<0:normal=-normal
		var depth:Vector3=-normal*.016
		quad(fallen,a,b,c,d,normal,Color.WHITE)
		quad(fallen,a+depth,d+depth,c+depth,b+depth,-normal,Color.WHITE)
		quad(fallen,b,c,c+depth,b+depth,Vector3.LEFT,Color.WHITE)
		quad(fallen,a+depth,a,d,d+depth,Vector3.RIGHT,Color.WHITE)
		if j==0:quad(fallen,a,b,b+depth,a+depth,Vector3.FORWARD,Color.WHITE)
		if j==15:quad(fallen,d+depth,c+depth,c,d,Vector3.BACK,Color.WHITE)

	var sheet_body:=StaticBody3D.new();sheet_body.name="FallenSheetBody"
	var shape:=BoxShape3D.new();shape.size=Vector3(.39,.62,.69)
	var col:=CollisionShape3D.new();col.shape=shape
	col.set_meta("house_boundary",true)
	sheet_body.set_meta("house_boundary",true)
	sheet_body.position=Vector3(-4.405,level(-4.405,base_z)+.39,base_z)
	sheet_body.add_child(col);add_child(sheet_body)
	register_solid.call(house,lot,Vector3(-4.405,0,base_z),Vector2(.39,.69))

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
	var cracks:=batch("RoofCracks",plain("cracks",Color("#3a3c33")))
	for cluster in [Vector2(2.45,-3.48),Vector2(2.7,-0.8),Vector2(-2.51,3.10),Vector2(-0.2,-3.60),Vector2(-2.46,-1.45),Vector2(-1.34,3.64)]:
		for i in range(110):
			var p:=Vector3(clampf(cluster.x+rng.randfn(0.0,0.25),-2.78,2.78),2.886+rng.randf_range(0.0,0.017),clampf(cluster.y+rng.randfn(0.0,0.43),-3.78,3.78))
			var dir:=Vector3.FORWARD.rotated(Vector3.UP,rng.randf_range(0,TAU))*rng.randf_range(0.045,0.13)
			var side:=dir.cross(Vector3.UP)*rng.randf_range(.30,.52)
			var tint:=Color("#8e7549").lerp(Color("#56452c"),rng.randf())
			# Oval tapered leaf with curled edges and raised midrib, not a long triangle.
			var tip:=p+dir+Vector3.UP*rng.randf_range(.006,.019)
			var root:=p-dir
			var mid:=p+Vector3.UP*.009
			var outline: Array[Vector3]=[root,p-dir*.42-side*.81,p+dir*.35-side,tip,p+dir*.35+side,p-dir*.42+side*.81]
			for k in range(6):
				tri(leaves,mid,outline[k],outline[(k+1)%6],Vector3.UP,tint*lerpf(.82,1.06,float(k)/5.0))
	for i in range(12):
		var p:=Vector3(2.3+rng.randf_range(-0.30,0.3),2.92,-2.6+rng.randf_range(-0.55,0.55))
		block(stone,p,Vector3(rng.randf_range(0.08,0.22),0.09,rng.randf_range(0.09,0.19)),Color.WHITE*rng.randf_range(.68,1.0),Basis(Vector3.UP,rng.randf()*TAU))
	for start in [Vector2(-0.42,2.9),Vector2(2.58,0.82),Vector2(-2.75,-1.28)]:
		var p:Vector2=start
		for i in range(12):
			var q:Vector2=p+Vector2(rng.randf_range(-.18,.18),rng.randf_range(-.32,-.12))
			if absf(q.x)>2.86 or absf(q.y)>3.8:break
			var a:=Vector3(p.x,2.876,p.y);var b:=Vector3(q.x,2.876,q.y);var s:Vector3=(b-a).cross(Vector3.UP).normalized()*rng.randf_range(.006,.014)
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
	# Open scupper and bent downpipe on the visible rear wall. Physical
	# geometry, positioned outside the wall; no new obstruction at ground level.
	var drain:=batch("RoofDrain",plain("drain",Color("#776e59")))
	var stain:=batch("DrainHardware",plain("drain_hardware",Color("#514e40")))
	var outlet:=Vector3(1.92,2.91,-4.17)
	rod(drain,outlet,Vector3(1.92,2.91,-4.35),.062,Color.WHITE,12)
	rod(drain,Vector3(1.92,2.91,-4.35),Vector3(1.92,2.72,-4.43),.055,Color.WHITE,10)
	rod(drain,Vector3(1.92,2.72,-4.43),Vector3(1.92,0.42,-4.43),.045,Color.WHITE,10)
	rod(drain,Vector3(1.92,.42,-4.43),Vector3(2.07,.29,-4.57),.045,Color.WHITE,10)
	for h in [.78,1.62,2.42]:
		block(stain,Vector3(1.92,h,-4.26),Vector3(.19,.055,.24),Color.WHITE)
	# Several small spalled concrete fragments collected beside the parapet.
	for i in range(6):
		var x:float=2.66-i*.083
		var z:float=-3.67+sin(float(i)*2.1)*.12
		broken_stone(stone,Vector3(x,2.876,z),Vector3(.10+i%3*.04,.055,.09),Color("#a99d87"))


func soil_strip(a: Vector2,b: Vector2,width: float) -> void:
	var st:=batch("SoilPath",plain("soil",Color("#9d8b70"),"res://assets/textures/terrain_cc0/ground/albedo.jpg"))
	var d:=a.direction_to(b);var side:=Vector2(-d.y,d.x)
	var count:=maxi(2,ceili(a.distance_to(b)/0.26))
	for i in range(count):
		var u:=a.lerp(b,float(i)/count);var v:=a.lerp(b,float(i+1)/count)
		var w:=width*(0.87+0.10*sin(float(i)*1.5));var w2:=width*(0.87+0.1*sin(float(i+1)*1.5))
		var p:=u-side*w;var q:=u+side*w;var r:=v+side*w2;var t:=v-side*w2
		quad(st,Vector3(p.x,level(p.x,p.y)+.022,p.y),Vector3(q.x,level(q.x,q.y)+.022,q.y),Vector3(r.x,level(r.x,r.y)+.022,r.y),Vector3(t.x,level(t.x,t.y)+.022,t.y),Vector3.UP,Color.WHITE*rng.randf_range(.84,1.0))

# Ground-conforming irregular soil islands inside the property. No hard
# rectangular overlay or change to the walkable terrain collision.
func soil_island(center: Vector2,radii: Vector2) -> void:
	var st:=batch("RootedSoil",plain("rooted_soil",Color("#88765b"),"res://assets/textures/terrain_cc0/ground/albedo.jpg"))
	var edge:=PackedVector2Array()
	for i in range(14):
		var a:float=float(i)*TAU/14.0
		edge.append(center+Vector2.from_angle(a)*radii*rng.randf_range(.78,1.08))
	for i in range(14):
		var p:Vector2=edge[i];var q:Vector2=edge[(i+1)%14]
		var u:Vector2=center.lerp(p,.51);var v:Vector2=center.lerp(q,.51)
		var c:=Vector3(center.x,level(center.x,center.y)+.028,center.y)
		var a:=Vector3(u.x,level(u.x,u.y)+.022,u.y)
		var b:=Vector3(v.x,level(v.x,v.y)+.022,v.y)
		tri(st,c,a,b,Vector3.UP,Color.WHITE.darkened(.12))
		quad(st,a,Vector3(p.x,level(p.x,p.y)+.018,p.y),Vector3(q.x,level(q.x,q.y)+.018,q.y),b,Vector3.UP,Color.WHITE*rng.randf_range(.82,.97))

func grass_edge(points: Array[Vector2]) -> void:
	var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.use_colors=true;mm.use_custom_data=true;mm.mesh=Grass.surface(true);mm.instance_count=points.size()
	for i in range(points.size()):
		var p:=points[i];var scale_value:=Vector3(rng.randf_range(.76,1.24),rng.randf_range(1.7,3.05),rng.randf_range(.76,1.24))
		mm.set_instance_transform(i,Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(scale_value),Vector3(p.x,level(p.x,p.y)+.012,p.y)))
		mm.set_instance_color(i,Color("#89935e").lerp(Color("#b9b18a"),rng.randf()))
		mm.set_instance_custom_data(i,Color(rng.randf_range(.36,.96),rng.randf(),0,1))
	var node:=MultiMeshInstance3D.new();node.name="WallWeeds";node.multimesh=mm;node.material_override=Grass.grass_material();node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(node)

func border_growth(points: Array[Vector2]) -> void:
	var st:=batch("DenseBorderGrowth",plain("border_leaves",Color.WHITE))
	var stems:=batch("DrySeedHeads",plain("seedheads",Color.WHITE))
	for i in range(points.size()):
		var p:Vector2=points[i]
		if i%5==0: continue
		var center:=Vector3(p.x,level(p.x,p.y)+.009,p.y)
		var hscale:float=rng.randf_range(.75,1.35)
		for j in range(16):
			var az:float=rng.randf()*TAU
			var dir:=Vector3(cos(az),0,sin(az))
			var side:=Vector3(-dir.z,0,dir.x)
			var start:=center+dir*rng.randf_range(.01,.13)
			var h:float=rng.randf_range(.27,.92)*hscale
			var width:float=rng.randf_range(.016,.037)
			var lean:float=rng.randf_range(.08,.27)
			var mid:=start+Vector3.UP*h*.56+dir*lean*.32
			var tip:=start+Vector3.UP*h+dir*lean
			var tone:=Color("#3a4d2a").lerp(Color("#707845"),rng.randf())
			quad(st,start-side*width,start+side*width,mid+side*width*.66,mid-side*width*.66,Vector3.UP,tone)
			tri(st,mid-side*width*.66,mid+side*width*.66,tip,Vector3.UP,tone.lightened(.10))
			if j==0 and i%3==0:
				var head:=center+Vector3.UP*(h+.20)+dir*.13
				rod(stems,center,head,.008,Color("#91845b"),5)
				rod(stems,head,head+Vector3.UP*.095,.019,Color("#b29b70"),5)
	# Add broadleaf undergrowth in a few natural clusters using the existing photographed atlas.
	var broad:=batch("BorderBroadleaves",Art.mesh_for("tree").surface_get_material(0))
	for i in range(0,points.size(),5):
		var p:Vector2=points[i]
		var center:=Vector3(p.x,level(p.x,p.y)+.14,p.y)
		for j in range(6):
			var angle:=rng.randf()*TAU
			var dir:=Vector3(cos(angle),rng.randf_range(.25,.85),sin(angle)).normalized()
			Art.spray(broad,center+dir*.12,dir,rng.randf_range(.28,.50),.20,Color("#54633a").lerp(Color("#788455"),rng.randf()),rng,Vector3.UP)

func boundary_material() -> Material:
	if materials.has("boundary_weathered"): return materials["boundary_weathered"]
	var mat := ShaderMaterial.new()
	mat.shader=Weather
	mat.set_shader_parameter("photograph",load("res://assets/models/house_model/cream.jpg"))
	mat.set_shader_parameter("detail_normal",load("res://assets/models/house_model/wall_normal.jpg"))
	mat.set_shader_parameter("paint",Color("#716e5d"))
	mat.set_shader_parameter("mode",7.0)
	materials["boundary_weathered"]=mat
	return mat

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
	var st:=batch("BoundaryMasonry",boundary_material())
	var cap:=batch("BoundaryCaps",boundary_material())
	var h:float=0.66
	var bottom:float=minf(level(a.x,a.y),level(b.x,b.y))-.04
	var top:float=maxf(level(a.x,a.y),level(b.x,b.y))+h
	# Broken upper course beside the entrance: a continuous lower wall,
	# exposed masonry in the physical notch, not a dark painted hole.
	if a.is_equal_approx(Vector2(-2.45,-5.50)):
		var low_top:float=top-.18
		block(st,Vector3(center.x,(low_top+bottom)*.5,center.y),Vector3(size.x,low_top-bottom,size.y),Color.WHITE)
		for span in [[0.0,.18],[.42,1.0]]:
			var first:float=span[0];var last:float=span[1]
			var mid:Vector2=a.lerp(b,(first+last)*.5)
			var wide:float=width*(last-first)
			block(st,Vector3(mid.x,low_top+.09,mid.y),Vector3(wide,.18,.18),Color.WHITE)
			block(cap,Vector3(mid.x,top+.026,mid.y),Vector3(wide+.035,.07,.23),Color.WHITE)
		var core:=batch("ExposedBoundaryCore",plain("boundary_core",Color("#8b7965"),"res://assets/textures/terrain_cc0/brick/albedo.jpg"))
		for k in range(3):
			var mid:Vector2=a.lerp(b,.21+.078*float(k))
			var hh:float=[.10,.045,.13][k]
			block(core,Vector3(mid.x,low_top+hh*.5,mid.y),Vector3(.22,hh,.145),Color.WHITE)
	else:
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
	soil_strip(Vector2(-4.0,-5.6),Vector2(-4.0,-2.22),.69)
	soil_strip(Vector2(-2.8,-4.56),Vector2(3.8,-4.56),.36)
	soil_strip(Vector2(4.45,-4.8),Vector2(4.45,4.1),.25)
	# Damp beds below the tree and along the garden boundary. Leave the
	# doorway, broken gate and gallery circulation lane unobstructed.
	soil_island(Vector2(3.95,-3.18),Vector2(.76,.67))
	soil_island(Vector2(3.67,-4.46),Vector2(.65,.35))
	soil_island(Vector2(-1.91,-4.67),Vector2(.61,.26))
	soil_island(Vector2(1.22,-4.64),Vector2(.72,.24))
	soil_island(Vector2(4.40,2.75),Vector2(.23,.72))
	# Weathered stepping slabs rise only a few centimetres above the terrain.
	var paving:=batch("PathPavers",plain("pavers",Color("#9b9380"),"res://assets/models/house_model/cream.jpg"))
	for i in range(7):
		var z:float=-5.40+i*.45
		for side in [-1.0,1.0]:
			var x:float=-4.0+side*.24+rng.randf_range(-.045,.045)
			block(paving,Vector3(x,level(x,z)+.032,z),Vector3(.43,.06,.40),Color.WHITE*rng.randf_range(.68,1.0),Basis(Vector3.UP,rng.randf_range(-.09,.09)))
	for i in range(26):
		var x:float=-2.86+float(i)*.218
		weeds.append(Vector2(x,-4.52+rng.randf_range(-.08,.12)))
	grass_edge(weeds)
	border_growth(weeds)
	var visible_points:Array[Vector2]=[]
	for center in [Vector2(2.6,-4.78),Vector2(1.65,-4.87),Vector2(-1.38,-4.84),Vector2(-2.12,-4.83),Vector2(-5.08,-4.62),Vector2(-5.12,-3.55),Vector2(3.92,-4.68)]:
		for j in range(7):
			visible_points.append(center+Vector2(rng.randf_range(-.19,.19),rng.randf_range(-.16,.16)))
	border_growth(visible_points)
	var perimeter:Array[Vector2]=[]
	for group in [Vector2(-6.76,-.88),Vector2(-6.81,.70),Vector2(-6.90,2.63),Vector2(-5.98,3.75)]:
		for j in range(4):
			perimeter.append(group+Vector2(rng.randf_range(-.15,.15),rng.randf_range(-.21,.21)))
	grass_edge(perimeter)
	border_growth(perimeter)
	# Three irregular, individually arranged broadleaf clusters rising over the wall.
	# Their roots stay on the garden side, away from the broken gate and entrance.
	var shrub_mesh:=batch("TallUnderstory",Art.mesh_for("tree").surface_get_material(0))
	for spec in [[Vector2(1.08,-4.81),.98],[Vector2(3.32,-4.66),1.12],[Vector2(-1.83,-4.93),.81]]:
		var p:Vector2=spec[0];var height:float=spec[1]
		var center:=Vector3(p.x,level(p.x,p.y)+.015,p.y)
		for j in range(8):
			var angle:float=j*2.39996+rng.randf_range(-.22,.22)
			var dir:=Vector3(cos(angle),rng.randf_range(.45,1.1),sin(angle)).normalized()
			var tip:=center+dir*height*rng.randf_range(.64,.99)
			Art.branch(shrub_mesh,center,tip,.012,.004,Color("#60583d"))
			Art.foliage_lobe(shrub_mesh,rng,tip,Vector3(.18,.15,.18),16,[Color("#415631"),Color("#647142"),Color("#58663a")],.23)
	# Rooted vine climbs the camera-facing corner, with branches and leaves.
	var vine:=batch("ClimbingVine",Art.mesh_for("tree").surface_get_material(0))
	var stems:=batch("VineStems",plain("stem",Color("#635d40")))
	var base:=Vector3(-3.075,level(-3.075,-4.10),-4.10)
	var previous:=base
	for i in range(25):
		var p:=Vector3(-3.08+0.06*sin(float(i)*.9),lerpf(base.y,3.40,float(i+1)/25.0),-4.09+0.06*cos(float(i)*.71))
		rod(stems,previous,p,0.011,Color.WHITE,5);previous=p
		for j in range(7):
			var dir:=Vector3(rng.randf_range(-.36,.29),rng.randf_range(-.18,.22),rng.randf_range(-.31,-.02))
			Art.spray(vine,p+dir*.3,dir, rng.randf_range(.22,.42),.12,Color("#55643b").lerp(Color("#84935b"),rng.randf()),rng,Vector3(-0.5,.4,-.7).normalized())
	var branch_start:=Vector3(-3.08,3.33,-4.09)
	for j in range(12):
		var at:=Vector3(-3.07+float(j+1)*.105,3.30-.13*sin(float(j)*.48),-4.10)
		rod(stems,branch_start,at,.009,Color.WHITE,5);branch_start=at
		for k in range(3):
			var direction:=Vector3(rng.randf_range(-.1,.24),rng.randf_range(-.4,.1),-.16)
			Art.spray(vine,at,direction,.24,.09,Color("#5a6940"),rng,Vector3(-.2,.5,-.8).normalized())
	# Baggage abandoned against the side wall, clear of the original door and
	# the central gallery circulation lane. Distinct cases, handles, trim, latches.
	var luggage:=batch("Suitcases",plain("leather",Color.WHITE,"res://assets/models/house_model/wall.jpg"))
	var fittings:=batch("CaseFittings",plain("fittings",Color("#a18e6b")))
	for spec in [[Vector2(-6.02,-.59),Vector3(.55,.76,.32),Color("#967854"),1.40]]:
		var p:Vector2=spec[0];var size:Vector3=spec[1];var at:=Vector3(p.x,level(p.x,p.y)+.10+size.y*.5,p.y);var rot:=Basis(Vector3.UP,spec[3]);var tint:Color=spec[2]
		case_shell(luggage,at,size,rot,tint)
		# Recessed front pocket and corner protection on the exposed fabric.
		block(luggage,at+rot*Vector3(0,-size.y*.07,-size.z*.49),Vector3(size.x*.70,size.y*.49,.026),tint.darkened(.16),rot)
		for sx in [-1.0,1.0]:
			rod(fittings,at+rot*Vector3(sx*size.x*.29,-size.y*.49,0),at+rot*Vector3(sx*size.x*.29,-size.y*.49,.055),.034,Color("#393a34"),8)
		for side_sign in [-1.0,1.0]:
			block(fittings,at+rot*Vector3(0,side_sign*size.y*.43,-size.z*.505),Vector3(size.x*.91,.022,.018),Color("#64523d"),rot)
		for s in [-1.0,1.0]:
			block(fittings,at+rot*Vector3(s*size.x*.32,0,-size.z*.505),Vector3(.032,size.y,.013),Color("#6b604b"),rot)
			block(fittings,at+rot*Vector3(s*size.x*.25,size.y*.10,-size.z*.515),Vector3(.08,.065,.028),Color.WHITE,rot)
		rod(fittings,at+rot*Vector3(-.10,size.y*.5+.04,0),at+rot*Vector3(.10,size.y*.5+.04,0),.025,Color("#675945"),8)
		for s in [-1.0,1.0]:rod(fittings,at+rot*Vector3(s*.10,size.y*.5,0),at+rot*Vector3(s*.10,size.y*.5+.04,0),.019,Color("#675945"),6)
	# An unfinished packing job is the focal point of this court. A real
	# imported table carries a partly open suitcase, lining and folded clothing.
	var table:=model.get_node("PackingTable") as Node3D
	if table.has_meta("packing_table_bounds"):
		var bounds:AABB=table.get_meta("packing_table_bounds")
		var top:Vector3=table.position+Vector3(bounds.get_center().x,bounds.end.y,bounds.get_center().z)
		var flat:=Basis(Vector3.UP,.12)*Basis(Vector3.RIGHT,-PI*.5)
		var pack_center:Vector3=top+Vector3(0,.056,.04)
		var pack_tone:=Color("#65746e")
		case_shell(luggage,pack_center,Vector3(.48,.56,.10),flat,pack_tone)
		var liner:=batch("OpenCaseLining",plain("lining",Color("#64594b")))
		var garments:=batch("PackedGarments",plain("garments",Color.WHITE))
		for sx in [-1.0,1.0]:
			block(luggage,pack_center+flat*Vector3(sx*.217,0,.062),Vector3(.04,.50,.095),pack_tone,flat)
		for sy in [-1.0,1.0]:
			block(luggage,pack_center+flat*Vector3(0,sy*.255,.062),Vector3(.42,.05,.095),pack_tone,flat)
		block(liner,pack_center+flat*Vector3(0,0,.054),Vector3(.38,.45,.012),Color.WHITE,flat)
		block(garments,pack_center+flat*Vector3(-.09,-.06,.088),Vector3(.17,.23,.044),Color("#b0a182"),flat*Basis(Vector3.BACK,.11))
		block(garments,pack_center+flat*Vector3(.10,.05,.091),Vector3(.15,.25,.050),Color("#795547"),flat*Basis(Vector3.BACK,-.09))
		var hinge:Vector3=pack_center+flat*Vector3(0,.277,.05)
		var open_basis:=Basis(Vector3.UP,.12)*Basis(Vector3.RIGHT,-.43)
		var lid_center:Vector3=hinge+open_basis*Vector3(0,.277,0)
		case_shell(luggage,lid_center,Vector3(.48,.56,.09),open_basis,pack_tone.darkened(.08))
		block(liner,lid_center+open_basis*Vector3(0,0,.047),Vector3(.39,.45,.016),Color.WHITE,open_basis)
		rod(fittings,hinge+flat*Vector3(-.19,0,0),hinge+flat*Vector3(.19,0,0),.015,Color("#5f584a"),8)
	# Overturned chair reuses the existing authored CC0 model and collider.
	var chair:Node3D=model.get_node("ChairAnchor/Chair")
	chair.rotation=Vector3(-1.40,.90,.07);chair.position=Vector3.ZERO;chair.scale=Vector3.ONE*.94
	# Seat the actual rotated imported model on the existing paved surface.
	var chair_bottom:float=INF
	for item in chair.find_children("*","MeshInstance3D",true,false):
		var part:=item as MeshInstance3D
		var bounds:AABB=chair.get_parent().global_transform.affine_inverse()*part.global_transform*part.get_aabb()
		chair_bottom=minf(chair_bottom,bounds.position.y)
	if chair_bottom!=INF: chair.position.y=.095-chair_bottom
	var chair_bounds:=AABB()
	var chair_found:bool=false
	for item in chair.find_children("*","MeshInstance3D",true,false):
		var part:=item as MeshInstance3D
		var bounds:AABB=chair.get_parent().global_transform.affine_inverse()*part.global_transform*part.get_aabb()
		chair_bounds=chair_bounds.merge(bounds) if chair_found else bounds
		chair_found=true
	if chair_found:
		# Center the fallen footprint around the hand-placed anchor.
		var center:Vector3=chair_bounds.get_center()
		var recenter:=Vector3(-center.x,0,-center.z)
		chair.position+=recenter
		chair_bounds.position+=recenter
		var collider:CollisionShape3D=model.get_node("ChairAnchor/ChairBody/ChairCollision")
		var shape:=BoxShape3D.new();shape.size=chair_bounds.size
		collider.shape=shape;collider.position=chair_bounds.get_center()
		model.get_node("ChairAnchor").set_meta("fallen_chair_bounds",chair_bounds)
		register_solid.call(house,lot,model.get_node("ChairAnchor").position+chair_bounds.get_center(),Vector2(chair_bounds.size.x,chair_bounds.size.z))
	var boards:=batch("IncompleteBarricade",plain("wood",Color("#8b7a62"),"res://assets/textures/terrain_cc0/wood_planks/albedo.jpg"))
	var steel:=batch("BrokenGate",plain("rust",Color("#805a40")))
	var anchor:=Vector3(-2.44,level(-2.44,-5.45),-5.45)
	# Bent gate leaf is folded back along the boundary, NOT across the opening.
	var gate_end:=anchor+Vector3(-.87,.0,.30)
	for h in [.13,.80]:rod(steel,anchor+Vector3.UP*h,gate_end+Vector3.UP*(h-.11),.023,Color("#4d493c"),6)
	for i in range(6):
		var p:=anchor.lerp(gate_end,float(i)/5.0)
		rod(steel,p+Vector3.UP*.13,p+Vector3(rng.randf_range(-.035,.06),.83-float(i)*.021,.045),.016,Color.WHITE,6)
	# Loose boards leaning together, with two braces, not a uniform row of stakes.
	for i in range(4):
		var z:float=-2.78+i*.15
		var p:=Vector3(-3.38,level(-3.38,z)+.44,z)
		block(boards,p,Vector3(.062,.84,.13),Color.WHITE*rng.randf_range(.75,1.0),Basis(Vector3.BACK,.22+i*.025))
	for h in [.25,.57]:
		var at:=Vector3(-3.48,level(-3.48,-2.55)+h,-2.55)
		block(boards,at,Vector3(.055,.12,.75),Color("#c7b695"),Basis(Vector3.RIGHT,.05))
	# Broken masonry and leaf clusters at the boundary, away from the entrance.
	var rubble:=batch("YardRubble",plain("rubble",Color("#b6aa91"),"res://assets/models/house_model/concrete.jpg"))
	# Fallen timber and a small open crate beside the packed luggage. The entrance remains clear.
	for i in range(3):
		var x:float=-4.45+i*.11;var z:float=-3.24+i*.05
		block(boards,Vector3(x,level(x,z)+.037,z),Vector3(.08,.05,.72-i*.12),Color("#a29070"),Basis(Vector3.UP,.15+i*.13))
	# The evacuation cluster is composed against the court perimeter, in the
	# open camera-facing space rather than hidden beneath the gallery.
	var cloth:=batch("DroppedCloth",plain("cloth",Color("#806655")))
	var cloth_center:=Vector2(-5.26,.18)
	var floor_y:float=level(cloth_center.x,cloth_center.y)+.118
	var rows:Array[PackedVector3Array]=[]
	for i in range(5):
		var row:=PackedVector3Array()
		for j in range(5):
			var x:float=cloth_center.x+(float(i)-2.0)*.085
			var z:float=cloth_center.y+(float(j)-2.0)*.095
			row.append(Vector3(x,floor_y+.025+.033*sin(float(i)*2.0+float(j)*1.45),z+.018*sin(float(i)*1.7)))
		rows.append(row)
	for i in range(4):
		for j in range(4):
			var a:Vector3=rows[i][j];var b:Vector3=rows[i+1][j];var c:Vector3=rows[i+1][j+1];var e:Vector3=rows[i][j+1]
			var n:Vector3=(e-a).cross(b-a).normalized()
			if n.y<0:n=-n
			quad(cloth,a,b,c,e,n,Color.WHITE*lerpf(.8,1.06,float(j)/3.0))
	var litter:=batch("YardLitter",plain("litter",Color.WHITE))
	for cluster in [Vector2(-2.70,-4.85),Vector2(3.68,-4.8),Vector2(-3.63,-3.27),Vector2(4.35,2.7)]:
		for i in range(9):
			var p:Vector2=cluster+Vector2(rng.randf_range(-.24,.24),rng.randf_range(-.22,.22))
			var size:=Vector3(rng.randf_range(.08,.19),rng.randf_range(.045,.11),rng.randf_range(.08,.18))
			broken_stone(rubble,Vector3(p.x,level(p.x,p.y)+.008,p.y),size,Color.WHITE*rng.randf_range(.65,1.0))
		for i in range(24):
			var p:Vector2=cluster+Vector2(rng.randf_range(-.44,.44),rng.randf_range(-.36,.36))
			var at:=Vector3(p.x,level(p.x,p.y)+.035,p.y)
			var d:=Vector3.FORWARD.rotated(Vector3.UP,rng.randf()*TAU)*rng.randf_range(.035,.10)
			var side:=d.cross(Vector3.UP)*.36
			tri(litter,at-d,at+side,at+d+Vector3.UP*.012,Vector3.UP,Color("#97845c"))
			tri(litter,at-d,at+d+Vector3.UP*.012,at-side,Vector3.UP,Color("#756346"))

var decay_phase:int=0
func begin_build(parent_house:Node3D,record:Dictionary,height_field,ground_fn:Callable,solid_fn:Callable)->void:
	house=parent_house;lot=record;field=height_field;ground_at=ground_fn;register_solid=solid_fn
	rng.seed=194123
	decay_phase=0
func build_step()->bool:
	var model:Node3D=get_parent()
	var architecture:Node3D=model.get_node("Architecture")
	match decay_phase:
		0: replace_window(architecture)
		1: zinc_finish(architecture)
		2: roof()
		3: yard_details(model)
		4: finish_batches()
		_: return true
	decay_phase+=1
	return decay_phase>=5
func build(parent_house:Node3D,record:Dictionary,height_field,ground_fn:Callable,solid_fn:Callable)->void:
	begin_build(parent_house,record,height_field,ground_fn,solid_fn)
	while not build_step():pass
