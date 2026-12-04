extends RefCounted
## Dense textured grass ribbons. An authored procedural blade atlas supplies
## fine silhouettes without paying for hundreds of triangles per patch.
const NEAR_CARDS: int = 16
const MID_CARDS: int = 7
const ATLAS_WIDTH: int = 1024
const ATLAS_HEIGHT: int = 1024
const PATCH_RADIUS: float = 0.57
static var meshes: Dictionary = {}
static var material: ShaderMaterial
static var atlas: ImageTexture

static func make_atlas() -> Image:
	# Four independent silhouettes per species; padded tiles prevent sampling neighbors.
	var img := Image.create_empty(ATLAS_WIDTH,ATLAS_HEIGHT,false,Image.FORMAT_RGBA8)
	img.fill(Color(0.30,0.34,0.18,0.0))
	var rng := RandomNumberGenerator.new()
	var palette: Array[Color] = [Color("#6d7b48"),Color("#7f8751"),Color("#9b9862"),Color("#5e693e"),Color("#b0a177")]
	for species in range(3):
		for variant in range(4):
			rng.seed = 592581+species*971+variant*131
			var ox: int = variant*256
			var oy: int = species*256
			for i in range([33,25,16][species]):
				var root: float = rng.randf_range(28.0,228.0)
				var height: int = rng.randi_range(80,225)
				var width: float = rng.randf_range(2.1,4.3) if species!=2 else rng.randf_range(1.7,3.5)
				var curve: float = rng.randf_range(-28.0,28.0)
				var color: Color = palette[rng.randi_range(0,palette.size()-1)]
				for y in range(height):
					var t: float = float(y)/height
					var x: float = root+curve*t*t
					var half: float = maxf(0.4,width*pow(1.0-t,0.65))
					# Sparse dry seed heads on tall weeds, not flowers on every blade.
					if species==2 and i%3==0 and t>0.78: half = maxf(half,3.2*sin((t-0.78)/0.22*PI))
					for px in range(maxi(8,floori(x-half-1.0)),mini(248,ceili(x+half+1.0))):
						var dist: float = absf(float(px)+0.5-x)
						var coverage: float = clampf(half+0.65-dist,0.0,1.0)
						if coverage<0.04: continue
						var tone: Color = (Color("#b7a17b") if species==2 and i%3==0 and t>0.78 else color)*lerpf(0.70,1.20,t)
						tone.a = coverage
						var row: int = oy+247-y
						if coverage>=img.get_pixel(ox+px,row).a: img.set_pixel(ox+px,row,tone)
	img.generate_mipmaps()
	return img

static func surface(near: bool) -> ArrayMesh:
	if meshes.has(near): return meshes[near]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count: int = NEAR_CARDS if near else MID_CARDS
	for i in range(count):
		var rng := RandomNumberGenerator.new()
		rng.seed = 72817+i*113
		var angle: float = rng.randf_range(0.0,PI)
		var across := Vector3(cos(angle),0,sin(angle))
		var facing := Vector3(-across.z,0,across.x)
		# Independent scattered groups, no straight rows or star-shaped spokes.
		var polar: float = rng.randf_range(0,TAU)
		var radius: float = sqrt(rng.randf())*0.38
		var center := Vector3(cos(polar)*radius,-0.026,sin(polar)*radius)
		if i<4: center = Vector3(cos(i*PI*0.5)*0.28,-0.026,sin(i*PI*0.5)*0.28)
		var width: float = rng.randf_range(0.105,0.165)
		var height: float = rng.randf_range(0.22,0.39)
		var lean: Vector3 = facing*rng.randf_range(-0.04,0.04)
		var a: Vector3 = center-across*width
		var b: Vector3 = center+across*width
		var c: Vector3 = a+Vector3.UP*height+lean
		var d: Vector3 = b+Vector3.UP*height+lean
		for v in [0,1,2,2,1,3]:
			st.set_normal(Vector3.UP)
			st.set_color(Color.WHITE)
			var uv: Vector2 = [Vector2(0,1),Vector2(1,1),Vector2(0,0),Vector2(1,0)][v]
			st.set_uv(uv)
			st.set_uv2(Vector2(float(i%4),float(i)/NEAR_CARDS))
			st.add_vertex([a,b,c,d][v])
	var mesh: ArrayMesh = st.commit()
	meshes[near] = mesh
	return mesh

static func grass_material() -> ShaderMaterial:
	if material==null:
		atlas = ImageTexture.create_from_image(make_atlas())
		material = ShaderMaterial.new()
		material.shader = preload("res://shaders/natural_grass.gdshader")
		material.set_shader_parameter("blades",atlas)
	return material
