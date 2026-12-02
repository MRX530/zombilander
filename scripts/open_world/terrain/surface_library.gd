extends RefCounted
## Shared, deterministic, mipmapped material tiles. No per-object texture allocation.
const SIZE: int = 256
static var tiles: Dictionary = {}

# Periodic noise without UV seams. Each octave wraps on its own lattice.
static func lattice(x: int,y: int,period: int,seed_value: int) -> float:
	return float(posmod(hash([posmod(x,period),posmod(y,period),seed_value]),65536))/65535.0

static func noise(u: float,v: float,period: int,seed_value: int) -> float:
	var x: float = u*period
	var y: float = v*period
	var ix: int = floori(x)
	var iy: int = floori(y)
	var sx: float = smoothstep(0.0,1.0,x-ix)
	var sy: float = smoothstep(0.0,1.0,y-iy)
	return lerpf(lerpf(lattice(ix,iy,period,seed_value),lattice(ix+1,iy,period,seed_value),sx),lerpf(lattice(ix,iy+1,period,seed_value),lattice(ix+1,iy+1,period,seed_value),sx),sy)

static func tile(kind: String) -> ImageTexture:
	if tiles.has(kind): return tiles[kind]
	var image = Image.create(SIZE,SIZE,false,Image.FORMAT_RGB8)
	for y in range(SIZE):
		for x in range(SIZE):
			var u: float = float(x)/SIZE
			var v: float = float(y)/SIZE
			var seed_value: int = int(hash(kind))
			var broad: float = noise(u,v,4,seed_value)
			var fine: float = noise(u,v,23,seed_value+11)
			var grain: float = lattice(x,y,SIZE,seed_value+37)
			var value: float = clampf(0.80+0.25*(broad-0.5)+0.20*(fine-0.5)+0.15*(grain-0.5),0.0,1.0)
			var color = Color(value,value,value)
			match kind:
				"soil":
					var mottling: float = noise(u,v,9,seed_value+93)
					var dirt: float = clampf(0.18+broad*0.50+mottling*0.22+fine*0.15,0.0,1.0)
					color = Color(dirt,value*0.92+fine*0.08,clampf(0.46+grain*0.19+mottling*0.24,0.0,1.0))
				"asphalt":
					var repair: float = smoothstep(0.62,0.81,broad)*smoothstep(0.23,0.52,fine)
					value = clampf(value-0.17*repair+0.20*(grain-0.5),0.0,1.0)
					color = Color(value,repair,1.0)
				"plaster":
					var streak: float = noise(u,0.0,17,seed_value+3)*noise(u,v,5,seed_value+5)
					var chip: float = smoothstep(0.60,0.85,fine)*0.35
					value = clampf(value-streak*0.36-chip,0.0,1.0)
					color = Color(value,value*0.98,value*0.94)
				"roof":
					var row: float = fposmod(v*12.0,1.0)
					var tile_u: float = fposmod(u*10.0+0.5*float(posmod(floori(v*12.0),2)),1.0)
					var seam: float = 1.0-minf(smoothstep(0.01,0.08,minf(row,1.0-row)),smoothstep(0.01,0.06,minf(tile_u,1.0-tile_u)))
					var tile_shade: float = lattice(floori(u*10.0+0.5*float(posmod(floori(v*12.0),2))),floori(v*12.0),60,seed_value+77)
					value = clampf(value-0.46*seam+0.13*sin(row*PI)+0.24*(tile_shade-0.5),0.0,1.0)
					color = Color(value,value*0.97,value*0.92)
				"wood":
					var plank: float = fposmod(v*9.0,1.0)
					var joint: float = 1.0-smoothstep(0.01,0.065,minf(plank,1.0-plank))
					var grain_line: float = absf(sin(TAU*(v*32.0+0.5*sin(TAU*u))))
					value = clampf(value-0.38*joint-0.13*(1.0-smoothstep(0.05,0.24,grain_line)),0.0,1.0)
					color = Color(value,value*0.95,value*0.84)
				"bark":
					var groove: float = absf(sin(TAU*(13.0*u)+1.5*sin(TAU*v)+sin(TAU*(2.0*u+2.0*v))))
					value = clampf(value-0.36*(1.0-smoothstep(0.04,0.28,groove)),0.0,1.0)
					color = Color(value,value*0.94,value*0.87)
				"leaves":
					value = clampf(value+0.18*(fine-0.5),0.0,1.0)
					color = Color(value*0.94,value,value*0.90)
			image.set_pixel(x,y,color)
	if kind=="asphalt": paint_cracks(image)
	image.generate_mipmaps()
	var texture: ImageTexture = ImageTexture.create_from_image(image)
	tiles[kind] = texture
	return texture

## Sparse seeded cracks with uneven branches, baked once into the shared tile.
static func paint_cracks(image: Image) -> void:
	var rng = RandomNumberGenerator.new()
	rng.seed = 38291
	for i in range(4):
		var p = Vector2(rng.randf_range(0,SIZE),rng.randf_range(0,SIZE))
		var angle: float = rng.randf_range(0,TAU)
		for j in range(rng.randi_range(4,9)):
			angle += rng.randf_range(-0.65,0.65)
			var q: Vector2 = p+Vector2.from_angle(angle)*rng.randf_range(4,14)
			crack_line(image,p,q,0.48)
			if j%3==1:
				var fork: Vector2 = p+Vector2.from_angle(angle+rng.randf_range(0.7,1.9))*rng.randf_range(8,19)
				crack_line(image,p,fork,0.59)
			p = q

static func crack_line(image: Image,a: Vector2,b: Vector2,darkness: float) -> void:
	var steps: int = maxi(1,ceili(a.distance_to(b)*1.5))
	for i in range(steps+1):
		var p: Vector2i = Vector2i(a.lerp(b,float(i)/steps).round())
		var x: int = posmod(p.x,SIZE)
		var y: int = posmod(p.y,SIZE)
		var c: Color = image.get_pixel(x,y)
		image.set_pixel(x,y,Color(c.r,c.g,minf(c.b,1.0-darkness)))
		var neighbor: int = posmod(x+1,SIZE)
		var adjacent: Color = image.get_pixel(neighbor,y)
		image.set_pixel(neighbor,y,Color(adjacent.r,adjacent.g,minf(adjacent.b,0.88)))

static func material(kind: String,tint: Color) -> StandardMaterial3D:
	var mat = StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.albedo_texture = tile(kind)
	mat.roughness = 0.94
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return mat
