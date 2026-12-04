extends RefCounted
## Dense textured grass ribbons. An authored procedural blade atlas supplies
## fine silhouettes without paying for hundreds of triangles per patch.
const NEAR_CARDS: int = 20
const MID_CARDS: int = 7
const ATLAS_WIDTH: int = 512
const ATLAS_HEIGHT: int = 256
const PATCH_RADIUS: float = 0.57
static var meshes: Dictionary = {}
static var material: ShaderMaterial
static var atlas: ImageTexture

static func make_atlas() -> Image:
	var img := Image.create_empty(ATLAS_WIDTH,ATLAS_HEIGHT,false,Image.FORMAT_RGBA8)
	# Extend leaf-colored RGB outside the silhouette for clean mip filtering.
	img.fill(Color(0.28,0.36,0.17,0.0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 592581
	var palette: Array[Color] = [Color("#536b36"),Color("#697e3e"),Color("#81904a"),Color("#485b30"),Color("#99905b"),Color("#747e42")]
	# Each ribbon contains dozens of individually curved, tapered leaves.
	# Draw back leaves first, then lighter stems and occasional dried leaves.
	for i in range(78):
		var root: float = rng.randf_range(28.0,484.0)
		var height: int = rng.randi_range(40,230)
		# Stagger leaf roots and shorten stems near each edge.
		height = int(float(height)*lerpf(0.45,1.0,smoothstep(0.0,105.0,minf(root,512.0-root))))
		var width: float = rng.randf_range(2.2,6.0)
		var curve: float = rng.randf_range(-54.0,54.0)
		var lean: float = rng.randf_range(-15.0,15.0)
		var color: Color = palette[rng.randi_range(0,palette.size()-1)].lerp(Color("#a3ad71"),rng.randf()*0.16)
		for y in range(height):
			var t: float = float(y)/height
			var x: float = root+lean*t+curve*t*t
			var half: float = maxf(0.33,width*pow(1.0-t,0.75))
			var row: int = ATLAS_HEIGHT-1-y
			for px in range(maxi(0,floori(x-half-1.0)),mini(ATLAS_WIDTH,ceili(x+half+1.0))):
				var dist: float = absf(float(px)+0.5-x)
				var coverage: float = clampf(half+0.65-dist,0.0,1.0)
				if coverage<0.02: continue
				var tone: Color = color * lerpf(0.78,1.20,smoothstep(0.0,0.76,t))*lerpf(0.88,1.05,1.0-clampf(dist/half,0.0,1.0))
				tone.a = coverage
				if coverage>=img.get_pixel(px,row).a: img.set_pixel(px,row,tone)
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
		var slot: int = posmod(i*7,20)
		var center := Vector3((float(slot%5)-2.0)*0.16+rng.randf_range(-0.065,0.065),-0.035,(float(floori(float(slot)/5.0))-1.5)*0.21+rng.randf_range(-0.07,0.07))
		var width: float = rng.randf_range(0.13,0.18)
		var height: float = rng.randf_range(0.25,0.39)
		var lean: Vector3 = facing*rng.randf_range(-0.065,0.065)
		var a: Vector3 = center-across*width
		var b: Vector3 = center+across*width
		var c: Vector3 = a+Vector3.UP*height+lean
		var d: Vector3 = b+Vector3.UP*height+lean
		for v in [0,1,2,2,1,3]:
			st.set_normal(Vector3.UP)
			st.set_color(Color.WHITE)
			var uv: Vector2 = [Vector2(0,1),Vector2(1,1),Vector2(0,0),Vector2(1,0)][v]
			if i%2==1: uv.x = 1.0-uv.x
			st.set_uv(uv)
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
