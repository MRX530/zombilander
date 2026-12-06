extends RefCounted
## Original branch-and-leaf botanical kit. Grounded meshes in metres, shared by chunks.
static var cache: Dictionary = {}
static var material: ShaderMaterial

static func face(st: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,tint: Color,hint: Vector3,surface_kind: float = 0.0) -> void:
	var n: Vector3 = (c-a).cross(b-a)
	if n.length_squared()<0.000000001: return
	if n.dot(hint)<0.0:
		var tmp: Vector3 = b
		b = c
		c = tmp
		n = -n
	for p in [a,b,c]:
		st.set_normal(n.normalized())
		st.set_color(tint)
		st.set_uv(Vector2(p.x,p.z))
		st.set_uv2(Vector2(surface_kind,0.0))
		st.add_vertex(p)

## Four-triangle, folded leaf. Broadleaf silhouettes are not solid canopy balls.
static func leaf(st: SurfaceTool,base: Vector3,dir: Vector3,length: float,width: float,tint: Color,rng: RandomNumberGenerator) -> void:
	var axis: Vector3 = dir.normalized()
	var side: Vector3 = axis.cross(Vector3.UP).normalized()
	if side.length_squared()<0.1: side = Vector3.RIGHT
	side = side.rotated(axis,rng.randf_range(-0.55,0.55))
	var normal: Vector3 = side.cross(axis).normalized()
	if normal.y<0: normal = -normal
	var middle: Vector3 = base+axis*length*0.46
	var tip: Vector3 = base+axis*length-Vector3.UP*length*0.11
	var ridge: Vector3 = middle+normal*length*0.09
	var left: Vector3 = middle-side*width
	var right: Vector3 = middle+side*width
	face(st,base,left,ridge,tint.darkened(0.05),normal,2.0)
	face(st,left,tip,ridge,tint,normal,2.0)
	face(st,base,ridge,right,tint*0.91,normal,2.0)
	face(st,ridge,tip,right,tint.lightened(0.04),normal,2.0)

## A small group of actual leaf silhouettes on a tilted card. Numerous cards
## distributed around three-dimensional branches, not a flat canopy billboard.
static func spray(st: SurfaceTool,base: Vector3,dir: Vector3,length: float,width: float,tint: Color,rng: RandomNumberGenerator,volume_normal: Vector3 = Vector3.UP) -> void:
	var axis: Vector3 = dir.normalized()
	var side: Vector3 = axis.cross(Vector3.UP).normalized()
	if side.length_squared()<0.1: side = Vector3.RIGHT
	side = side.rotated(axis,rng.randf_range(-0.65,0.65))
	var normal: Vector3 = side.cross(axis).normalized()
	if normal.y<0.0: normal = -normal
	var across: Vector3 = side*width*2.30
	var a: Vector3 = base-across
	var b: Vector3 = base+across
	var c: Vector3 = a+axis*length*1.4
	var d: Vector3 = b+axis*length*1.4
	var tile: int = rng.randi_range(0,3)
	var uv_origin := Vector2(tile%2,floori(float(tile)/2.0))*0.5
	for index in [0,1,2,2,1,3]:
		st.set_normal(volume_normal)
		st.set_color(tint)
		var uv: Vector2 = [Vector2(0,1),Vector2(1,1),Vector2(0,0),Vector2(1,0)][index]
		st.set_uv(uv_origin+Vector2.ONE*0.002+uv*0.496)
		st.set_uv2(Vector2(1.0,0.0))
		st.add_vertex([a,b,c,d][index])

# Multiple overlapping, irregular lobes anchored at the tips of real branches.
# The atlas cards face varied directions around a volume rather than a flat fan.
static func foliage_lobe(st: SurfaceTool,rng: RandomNumberGenerator,center: Vector3,radii: Vector3,count: int,tones: Array[Color],length: float) -> void:
	for j in range(count):
		var y: float = 1.0-2.0*(float(j)+0.5)/float(count)
		var angle: float = j*2.399963+rng.randf_range(-0.28,0.28)
		var radial := Vector3(cos(angle)*sqrt(1.0-y*y),y,sin(angle)*sqrt(1.0-y*y))
		var root: Vector3 = center+radial*radii*rng.randf_range(0.45,0.98)
		var direction := Vector3(radial.x,rng.randf_range(-0.35,0.75),radial.z).normalized()
		var size: float = length*rng.randf_range(0.72,1.28)
		var tint: Color = tones[rng.randi_range(0,tones.size()-1)]*lerpf(0.72,1.12,(y+1.0)*0.5)
		spray(st,root,direction,size,size*rng.randf_range(0.28,0.39),tint,rng,(radial*0.56+Vector3.UP*0.74).normalized())

static func shrub(st: SurfaceTool,rng: RandomNumberGenerator,variant: int) -> void:
	var bark := Color("#665c4b")
	var tones: Array[Color] = [Color("#394b28"),Color("#4e6132"),Color("#647444"),Color("#77764a")]
	var wide: float = [1.08,0.83,1.19][variant]
	var tall: float = [1.0,1.23,0.79][variant]
	for i in range(7):
		var angle: float = i*2.399963+rng.randf_range(-0.35,0.35)
		var axis := Vector3(cos(angle),0,sin(angle))
		var radius: float = rng.randf_range(0.17,0.34)*wide
		var height: float = rng.randf_range(0.34,0.60)*tall
		var fork: Vector3 = axis*radius*0.38+Vector3.UP*height*0.47
		var end: Vector3 = axis*radius+Vector3.UP*height
		branch(st,Vector3.ZERO,fork,0.014,0.008,bark)
		branch(st,fork,end,0.008,0.003,bark)
		foliage_lobe(st,rng,end,Vector3(0.16*wide,0.15*tall,0.16*wide),30,tones,0.115)

# Bent, folded frond geometry with a scanned-leaflet atlas: the leaflets
# need not be separate triangles, yet the rachis has a real 3D arch.
static func palm_frond(st: SurfaceTool,origin: Vector3,outward: Vector3,length: float,lift: float,droop: float,width: float,variant: int,tint: Color) -> void:
	var side := Vector3(-outward.z,0,outward.x)
	var tile := Vector2(variant%2,floori(float(variant)/2.0))*0.5
	for i in range(8):
		var a: float = float(i)/8.0
		var b: float = float(i+1)/8.0
		var p: Vector3 = origin+outward*a*length+Vector3.UP*(sin(a*PI)*lift-a*a*droop)
		var q: Vector3 = origin+outward*b*length+Vector3.UP*(sin(b*PI)*lift-b*b*droop)
		var p_drop: float = sin(a*PI)*0.045
		var q_drop: float = sin(b*PI)*0.045
		for sign_value in [-1.0,1.0]:
			var e: Vector3 = p+side*sign_value*width-Vector3.UP*p_drop
			var f: Vector3 = q+side*sign_value*width-Vector3.UP*q_drop
			var points := [p,e,q,f]
			var u: float = 0.0 if sign_value<0 else 1.0
			var uv := [Vector2(0.5,1.0-a),Vector2(u,1.0-a),Vector2(0.5,1.0-b),Vector2(u,1.0-b)]
			var n: Vector3 = (Vector3.UP+side*sign_value*0.25+outward*(a-0.45)*0.35).normalized()
			for v in [0,1,2,2,1,3]:
				st.set_normal(n)
				st.set_color(tint)
				st.set_uv(tile+Vector2.ONE*0.002+uv[v]*0.496)
				st.set_uv2(Vector2(4.0,0.0))
				st.add_vertex(points[v])

static func caribbean_tree(st: SurfaceTool,rng: RandomNumberGenerator,kind: String) -> void:
	var bark := Color("#766c5b")
	if kind=="caribbean_palm":
		var palm_trunk := Vector3(0.062,0.76,0.015)
		var previous := Vector3.ZERO
		for i in range(6):
			var t: float = float(i+1)/6.0
			var at := Vector3(palm_trunk.x*t*t,palm_trunk.y*t,palm_trunk.z*t*t)
			branch(st,previous,at,lerpf(0.047,0.024,float(i)/6.0),lerpf(0.047,0.024,t),bark,3.0)
			previous = at
		for i in range(16):
			var angle: float = i*2.399963+rng.randf_range(-0.13,0.13)
			var outward := Vector3(cos(angle),0,sin(angle))
			var length: float = rng.randf_range(0.35,0.47) if i<12 else rng.randf_range(0.22,0.31)
			var lift: float = 0.12+0.065*float(i%3) if i<12 else 0.34
			var droop: float = 0.18+0.065*float(i%4) if i<12 else 0.055
			var variant: int = 3 if i in [0,4] else i%3
			palm_frond(st,palm_trunk,outward,length,lift,droop,rng.randf_range(0.115,0.155),variant,Color.WHITE)
		return
	var almond: bool = kind=="tree_alt"
	var trunk := Vector3(0.025,0.59,0.015)
	for i in range(4):
		var angle: float = i*TAU/4.0
		branch(st,Vector3(cos(angle)*0.085,-0.012,sin(angle)*0.085),Vector3(0.005,0.12,0),0.012,0.023,bark)
	branch(st,Vector3.ZERO,Vector3(-0.01,0.27,0.005),0.052,0.036,bark)
	branch(st,Vector3(-0.01,0.27,0.005),trunk,0.036,0.019,bark)
	var tones: Array[Color] = [Color("#36472b"),Color("#435631"),Color("#52643a"),Color("#657447"),Color("#797d4b")]
	for i in range(9):
		var angle: float = i*2.399963+rng.randf_range(-0.22,0.22)
		var direction := Vector3(cos(angle),0,sin(angle))
		var radius: float = rng.randf_range(0.19,0.32) if almond else rng.randf_range(0.13,0.26)
		var height: float = 0.56+float(i%3)*0.14 if almond else rng.randf_range(0.57,0.83)
		var base := Vector3(0.01,height*0.60,0)
		var fork: Vector3 = direction*radius*0.53+Vector3.UP*height*0.80
		var crown: Vector3 = direction*radius+Vector3.UP*height
		branch(st,base,fork,0.018,0.009,bark)
		branch(st,fork,crown,0.009,0.004,bark)
		var radii := Vector3(0.16,0.075 if almond else 0.13,0.16)
		foliage_lobe(st,rng,crown,radii,38,tones,0.078 if almond else 0.092)

static func branch(st: SurfaceTool,a: Vector3,b: Vector3,r0: float,r1: float,tint: Color,surface_kind: float = 0.0) -> void:
	var axis: Vector3 = (b-a).normalized()
	var right: Vector3 = axis.cross(Vector3.FORWARD).normalized()
	if right.length_squared()<0.1: right = Vector3.RIGHT
	var forward: Vector3 = axis.cross(right).normalized()
	for i in range(10):
		var u: Vector3 = right*cos(i*TAU/10.0)+forward*sin(i*TAU/10.0)
		var v: Vector3 = right*cos((i+1)*TAU/10.0)+forward*sin((i+1)*TAU/10.0)
		var color: Color = tint*(0.90+0.012*i)
		face(st,a+u*r0,a+v*r0,b+v*r1,color,u+v,surface_kind)
		face(st,a+u*r0,b+v*r1,b+u*r1,color,u+v,surface_kind)

static func blade(st: SurfaceTool,base: Vector3,direction: Vector3,h: float,w: float,tint: Color) -> void:
	var side := Vector3(-direction.z,0,direction.x)*w
	var mid: Vector3 = base+Vector3.UP*h*0.52+direction*h*0.11
	var tip: Vector3 = base+Vector3.UP*h+direction*h*0.33
	var ridge: Vector3 = mid+direction*w*0.48
	var root: Vector3 = base+direction*w*0.24
	# Folded blade, not a flat billboard. Dark roots and sunlit tips.
	for sign_value in [-1.0,1.0]:
		var edge: Vector3 = side*sign_value
		var tone: Color = tint*(0.82 if sign_value<0 else 1.03)
		face(st,base+edge,root,ridge,tone.darkened(0.20),direction,2.0)
		face(st,base+edge,ridge,mid+edge*0.67,tone,direction,2.0)
		face(st,mid+edge*0.67,ridge,tip,tone.lightened(0.10),direction,2.0)

static func banana(st: SurfaceTool,rng: RandomNumberGenerator) -> void:
	var trunk:=Color("#696e42")
	branch(st,Vector3.ZERO,Vector3(0,0.75,0),0.065,0.037,trunk)
	for i in range(7):
		var angle: float=i*2.399963+rng.randf_range(-0.2,0.2)
		var axis:=Vector3(cos(angle),0,sin(angle))
		var across:=Vector3(-axis.z,0,axis.x)
		var length: float=rng.randf_range(0.57,0.91)
		var root:=Vector3(0,0.59+float(i%3)*0.07,0)
		var lift: float=rng.randf_range(0.40,0.72)
		var drop: float=rng.randf_range(0.12,0.42)
		var tip_width: float=rng.randf_range(0.105,0.19)
		var tone: Color=[Color("#506637"),Color("#657645"),Color("#7b7b45")][i%3]
		for j in range(9):
			var a: float=float(j)/9.0
			var b: float=float(j+1)/9.0
			var p: Vector3=root+axis*length*a+Vector3.UP*(sin(a*PI*0.8)*lift-drop*a*a)
			var q: Vector3=root+axis*length*b+Vector3.UP*(sin(b*PI*0.8)*lift-drop*b*b)
			for side in [-1.0,1.0]:
				var wa: float=pow(sin(a*PI),0.65)*tip_width
				var wb: float=pow(sin(b*PI),0.65)*tip_width
				if (j+i)%4==2: wa*=0.74
				var e: Vector3=p+across*wa*side-Vector3.UP*wa*0.23
				var f: Vector3=q+across*wb*side-Vector3.UP*wb*0.23
				var tint: Color=tone*lerpf(0.84,1.08,a)*lerpf(0.9,1.02,rng.randf())
				var points: Array[Vector3]=[p,e,q,f]
				var uvs: Array[Vector2]=[Vector2(0.5,a),Vector2(0.5+0.5*side,a),Vector2(0.5,b),Vector2(0.5+0.5*side,b)]
				for v in [0,1,2,2,1,3]:
					st.set_normal((Vector3.UP+across*side*0.23-axis*0.15).normalized())
					st.set_color(tint)
					st.set_uv(uvs[v])
					st.set_uv2(Vector2(5.0,0.0))
					st.add_vertex(points[v])

static func mesh_for(kind: String) -> ArrayMesh:
	if cache.has(kind): return cache[kind]
	if material==null:
		material = ShaderMaterial.new()
		material.shader = preload("res://shaders/caribbean_botanical.gdshader")
		material.set_shader_parameter("leaf_atlas",preload("res://assets/textures/botanical_cc0/coastal_sprays.png"))
		material.set_shader_parameter("bark_atlas",preload("res://assets/textures/botanical_cc0/coastal_bark.jpg"))
		material.set_shader_parameter("palm_bark",preload("res://assets/textures/botanical_cc0/palm_bark.jpg"))
		material.set_shader_parameter("palm_fronds",preload("res://assets/textures/botanical_cc0/palm_fronds.png"))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(material)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(kind)
	if kind=="grass":
		for i in range(14):
			var angle: float = rng.randf_range(0,TAU)
			var dir := Vector3(cos(angle),0,sin(angle))
			var base: Vector3 = dir*rng.randf_range(0.035,0.38)
			var tint: Color = [Color("#536337"),Color("#697449"),Color("#3d512d"),Color("#897e50")][i%4]
			blade(st,base,dir,rng.randf_range(0.38,0.80),rng.randf_range(0.065,0.105),tint)
	elif kind=="banana":
		banana(st,rng)
	elif kind.begins_with("shrub"):
		shrub(st,rng,int(kind.right(1)) if kind!="shrub" else 0)
	else:
		caribbean_tree(st,rng,kind)
	var mesh: ArrayMesh = st.commit()
	cache[kind] = mesh
	return mesh
