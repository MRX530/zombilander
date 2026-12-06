extends Node3D
## Presentation only: deterministic static wear, bounded local lighting.
const Conditions = preload("res://scripts/open_world/environment/ambient_conditions.gd")
const MAX_MARKS: int = 28
var fill: OmniLight3D
var windows: Array[SpotLight3D] = []
var marks: Array[MultiMeshInstance3D] = []
var mark_positions: Array[Vector3] = []
var quality: int = 1
static var stain_texture: ImageTexture
static var crack_texture: ImageTexture

func setup(width: float,kind: String,site: String,seed_value: int,footprints: Array[Rect2],depth: float = 8.0) -> void:
	name = "InteriorAtmosphere"
	fill = OmniLight3D.new()
	fill.name = "SoftInteriorFill"
	fill.position = Vector3(0,3.25,0.5)
	fill.omni_range = maxf(9.5,maxf(width,depth)*1.15)
	fill.omni_attenuation = 0.75
	fill.light_color = Color("#b3c1cb") if kind in ["clinic","pharmacy"] else Color("#e0d5bd")
	fill.shadow_enabled = false
	add_child(fill)
	for side in [-1.0,1.0]:
		var light := SpotLight3D.new()
		light.position = Vector3(side*(width*0.5-1.05),1.75,-3.65)
		light.spot_range = maxf(6.5,depth*0.95)
		light.spot_angle = 47.0
		light.spot_attenuation = 1.35
		add_child(light)
		light.look_at(to_global(Vector3(side*(width*0.5-1.6),0.05,-0.3)))
		windows.append(light)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value,site,kind,"INT06"])
	var stains: Array[Transform3D] = []
	var cracks: Array[Transform3D] = []
	var damp: Array[Transform3D] = []
	for i in range(90):
		if stains.size()+cracks.size()>=MAX_MARKS: break
		var p := Vector2(rng.randf_range(-width*0.5+0.35,width*0.5-0.35),rng.randf_range(-depth*0.5+0.50,depth*0.5-0.65))
		if absf(p.x)<0.9 and p.y>depth*0.5-1.5: continue
		var occupied: bool = false
		for rect in footprints:
			if rect.grow(0.12).has_point(p):
				occupied = true
				break
		if occupied: continue
		var center := Vector3(p.x,0.029,p.y)
		mark_positions.append(center)
		var size: float = rng.randf_range(0.24,0.70)
		var light_basis := Basis(Vector3.UP,rng.randf_range(0.0,TAU))*Basis(Vector3.RIGHT,-PI*0.5)
		var light_transform := Transform3D(light_basis.scaled(Vector3(size,1.0,size)),center)
		if i%4==0 and kind!="house": cracks.append(light_transform)
		else: stains.append(light_transform)
	for i in range(8):
		var x: float = lerpf(-width*0.5+0.55,width*0.5-0.55,(float(i)+0.5)/8.0)
		var center := Vector3(x,0.28,-depth*0.5+0.25)
		var size: float = rng.randf_range(0.42,0.70)
		damp.append(Transform3D(Basis().scaled(Vector3(size,0.44,1.0)),center))
	marks.append(batch("FloorWear",stains,false,Color(0.24,0.20,0.13,0.48)))
	marks.append(batch("FloorCracks",cracks,true,Color(0.18,0.17,0.15,0.58)))
	marks.append(batch("WallDamp",damp,false,Color(0.25,0.30,0.20,0.46)))
	set_quality(1)
	refresh(12.0,0,{"window_left":{"state":"closed"},"window_right":{"state":"closed"}})

static func texture(cracked: bool) -> ImageTexture:
	if cracked and crack_texture!=null: return crack_texture
	if not cracked and stain_texture!=null: return stain_texture
	var image := Image.create(64,64,false,Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 804
	for y in range(64):
		for x in range(64):
			var p := Vector2(float(x)/31.5-1.0,float(y)/31.5-1.0)
			var edge: float = clampf(1.0-p.length()+0.12*sin(p.x*17.0)*cos(p.y*13.0),0.0,1.0)
			var alpha: float = smoothstep(0.0,0.55,edge)*rng.randf_range(0.42,1.0)
			if cracked:
				var line: float = 0.18*sin(p.y*8.0)+0.12*sin(p.y*17.0)
				var branch: float = absf(p.x-line-(p.y+0.15)*0.65)
				alpha = maxf(1.0-smoothstep(0.018,0.055,absf(p.x-line)),(1.0-smoothstep(0.015,0.045,branch))*float(p.y>0.0))*smoothstep(0.0,0.32,edge)
			image.set_pixel(x,y,Color(1,1,1,alpha))
	image.generate_mipmaps()
	var result := ImageTexture.create_from_image(image)
	if cracked: crack_texture = result
	else: stain_texture = result
	return result

func batch(label: String,transforms: Array[Transform3D],cracked: bool,tint: Color) -> MultiMeshInstance3D:
	var mesh := QuadMesh.new()
	mesh.size = Vector2.ONE
	var material := StandardMaterial3D.new()
	material.albedo_texture = texture(cracked)
	material.albedo_color = tint
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.roughness = 1.0
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in range(transforms.size()): mm.set_instance_transform(i,transforms[i])
	var node := MultiMeshInstance3D.new()
	node.name = label
	node.multimesh = mm
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node

func set_quality(level: int) -> void:
	quality = clampi(level,0,2)
	for mark in marks:
		mark.multimesh.visible_instance_count = ceili(float(mark.multimesh.instance_count)*[0.55,0.8,1.0][quality])
	for i in range(windows.size()):
		windows[i].shadow_enabled = quality>0 and i==0

func refresh(hour: float,weather: int,fixtures: Dictionary) -> void:
	var day: float = Conditions.daylight(hour)
	var attenuation: float = [1.0,0.85,0.62,0.42][clampi(weather,0,3)]
	fill.light_energy = lerpf(0.57,1.48,day*lerpf(0.65,1.0,attenuation))
	for i in range(windows.size()):
		var id: String = "window_left" if i==0 else "window_right"
		var state: String = fixtures.get(id,{}).get("state","closed")
		var transmission: float = {"closed":0.48,"open":1.0,"broken":0.92,"barred":0.13}.get(state,0.48)
		windows[i].light_color = Conditions.sun_color(hour,weather)
		windows[i].light_energy = lerpf(0.08,2.15,day)*attenuation*transmission
