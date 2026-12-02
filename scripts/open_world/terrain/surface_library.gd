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
					var dirt: float = smoothstep(0.40,0.72,broad)
					color = Color(value*lerpf(0.93,1.10,dirt),value*lerpf(1.03,0.90,dirt),value*lerpf(0.91,0.76,dirt))
				"asphalt":
					var crack: float = absf(sin(TAU*(2.0*u+v)+2.4*sin(TAU*v)+0.8*sin(TAU*3.0*u)))
					var fissure: float = (1.0-smoothstep(0.018,0.065,crack))*smoothstep(0.30,0.65,broad)
					value = clampf(value-0.43*fissure+0.12*(grain-0.5),0.0,1.0)
					color = Color(value,value,value*0.98)
				"plaster":
					var streak: float = noise(u,0.0,17,seed_value+3)*noise(u,v,5,seed_value+5)
					var chip: float = smoothstep(0.73,0.86,fine)*0.28
					value = clampf(value-streak*0.20-chip,0.0,1.0)
					color = Color(value,value*0.98,value*0.94)
				"roof":
					var row: float = fposmod(v*12.0,1.0)
					var tile_u: float = fposmod(u*10.0+0.5*float(posmod(floori(v*12.0),2)),1.0)
					var seam: float = 1.0-minf(smoothstep(0.01,0.08,minf(row,1.0-row)),smoothstep(0.01,0.06,minf(tile_u,1.0-tile_u)))
					value = clampf(value-0.32*seam+0.10*sin(row*PI),0.0,1.0)
					color = Color(value,value*0.97,value*0.92)
				"bark":
					var groove: float = absf(sin(TAU*(13.0*u)+1.5*sin(TAU*v)+sin(TAU*(2.0*u+2.0*v))))
					value = clampf(value-0.36*(1.0-smoothstep(0.04,0.28,groove)),0.0,1.0)
					color = Color(value,value*0.94,value*0.87)
				"leaves":
					value = clampf(value+0.18*(fine-0.5),0.0,1.0)
					color = Color(value*0.94,value,value*0.90)
			image.set_pixel(x,y,color)
	image.generate_mipmaps()
	var texture: ImageTexture = ImageTexture.create_from_image(image)
	tiles[kind] = texture
	return texture

static func material(kind: String,tint: Color) -> StandardMaterial3D:
	var mat = StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.albedo_texture = tile(kind)
	mat.roughness = 0.94
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return mat
