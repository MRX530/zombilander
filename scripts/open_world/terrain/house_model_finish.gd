extends RefCounted
## Hand-composed finish for the single preview property. No world generation changes.
const Art = preload("res://scripts/open_world/terrain/vegetation_art.gd")
const Realistic = preload("res://scripts/open_world/terrain/realistic_assets.gd")
const ROOT = "res://assets/models/house_model/"
const Weather = preload("res://shaders/house_model_weathering.gdshader")
static var finishes: Dictionary = {}
static var crown_mesh: ArrayMesh
static var pottery: Dictionary = {}

static func material(key: String, photo: String, normal: String, tint: Color, mode: float) -> ShaderMaterial:
	if finishes.has(key): return finishes[key]
	var mat := ShaderMaterial.new()
	mat.shader = Weather
	mat.set_shader_parameter("photograph",load(ROOT+photo+".jpg"))
	mat.set_shader_parameter("detail_normal",load(ROOT+normal+".jpg"))
	mat.set_shader_parameter("paint",tint)
	mat.set_shader_parameter("mode",mode)
	finishes[key] = mat
	return mat

static func architecture(model: Node3D) -> void:
	for item in model.get_node("Architecture").find_children("*","MeshInstance3D",true,false):
		for i in range(item.mesh.get_surface_count()):
			var source: Material = item.get_active_material(i)
			if source==null: continue
			var key: String = source.resource_name
			var replacement: Material
			if key.begins_with("01_"):
				replacement = material(key,"wall","wall_normal",Color("#6c8273"),0.0)
			elif key.begins_with("02_"):
				replacement = material(key,"wall_warm","wall_normal",Color("#828475"),0.0)
			elif key.begins_with("03_"):
				replacement = material(key,"cream","wall_normal",Color("#8b8d7e"),0.0)
			elif key.begins_with("04_"):
				replacement = material(key,"plinth","wall_normal",Color("#747c68"),1.0)
			elif key.begins_with("05_"):
				replacement = material(key,"concrete","concrete_normal",Color("#706d60"),2.0)
			elif key.begins_with("09_"):
				replacement = material(key,"zinc","zinc_normal",Color("#57594f"),5.0)
			elif key.begins_with("12_") and source is StandardMaterial3D:
				# Recycled black polyethylene, not the light grey imported plastic.
				var tank := source.duplicate() as StandardMaterial3D
				tank.albedo_color = Color("#343b35")
				tank.roughness = .88
				replacement=tank
			elif key.begins_with("13_"):
				replacement = material(key,"cream","wall_normal",Color("#858879"),6.0)
			if replacement!=null: item.set_surface_override_material(i,replacement)

static func crown() -> ArrayMesh:
	if crown_mesh!=null: return crown_mesh
	# Keep the scanned trunk and branches. Fill its broken decimated canopy
	# with photographed leaf clusters at the actual crown's branch envelope.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(Art.mesh_for("tree").surface_get_material(0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 194031
	var tones: Array[Color] = [Color("#35472d"),Color("#4a6037"),Color("#647449"),Color("#425637")]
	var groups: Array[Vector3] = [Vector3(-1.72,3.65,0.05),Vector3(-0.45,4.6,0.4),Vector3(0.95,4.35,0.05),Vector3(1.65,3.75,1.02),Vector3(-1.9,3.52,2.0),Vector3(-0.70,4.30,2.3),Vector3(0.64,4.7,2.5),Vector3(1.83,4.15,2.75),Vector3(0.70,3.68,3.75),Vector3(-0.88,3.63,3.47),Vector3(-0.10,5.0,1.38)]
	for center in groups:
		Art.foliage_lobe(st,rng,center,Vector3(0.84,0.58,0.88),128,tones,0.42)
	# Smaller overlapping sprays connect the gaps between main limbs without
	# creating a solid spherical silhouette.
	for center in [Vector3(-1.18,4.02,1.22),Vector3(.21,4.41,1.53),Vector3(1.31,3.95,1.91),Vector3(-.15,3.82,3.06),Vector3(-1.32,3.67,2.75)]:
		Art.foliage_lobe(st,rng,center,Vector3(.56,.37,.61),65,tones,.31)
	crown_mesh = st.commit()
	return crown_mesh

static func tree_finish(tree: Node3D, mesh: MeshInstance3D) -> void:
	# Alpha scissor avoids the blended, salt-and-pepper leaf sorting artefacts.
	for i in range(mesh.mesh.get_surface_count()):
		var source = mesh.get_active_material(i)
		if source is StandardMaterial3D and source.resource_name.contains("leaves"):
			var leaf := source.duplicate() as StandardMaterial3D
			leaf.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			leaf.alpha_scissor_threshold = 0.24
			leaf.albedo_color *= Color(0.72,0.80,0.64)
			leaf.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			leaf.cull_mode = BaseMaterial3D.CULL_DISABLED
			mesh.set_surface_override_material(i,leaf)
	# Child follows the scan's cutaway and LOD, rather than a separate tree.
	var foliage := MeshInstance3D.new()
	foliage.name = "CanopySprays"
	foliage.mesh = crown()
	mesh.add_child(foliage)

static func plant(anchor: Node3D, kind: String, size: float, yaw: float) -> void:
	var plant_mesh := MeshInstance3D.new()
	plant_mesh.mesh = Art.mesh_for(kind)
	plant_mesh.scale = Vector3.ONE*size
	plant_mesh.rotation.y = yaw
	anchor.add_child(plant_mesh)

# A small open vessel with real rim thickness, foot, inside and soil. One
# mesh per vessel; the hand-placed vegetation uses the existing CC0 atlas.
static func vessel(anchor: Node3D, radius: float, height: float, tint: Color, planted: bool) -> void:
	var key: String = str([radius,height,tint,planted])
	if not pottery.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.roughness = 0.94
		st.set_material(mat)
		var profile: Array[Vector2] = [Vector2(0.0,0.005),Vector2(radius*0.69,0.005),Vector2(radius*0.73,0.032),Vector2(radius*0.92,height*0.80),Vector2(radius,height*0.84),Vector2(radius,height),Vector2(radius*0.87,height),Vector2(radius*0.84,height*0.87),Vector2(radius*0.65,0.045),Vector2(0,0.045)]
		for j in range(profile.size()-1):
			for i in range(18):
				var a: float = float(i)*TAU/18.0
				var b: float = float(i+1)*TAU/18.0
				var p := Vector3(cos(a)*profile[j].x,profile[j].y,sin(a)*profile[j].x)
				var q := Vector3(cos(b)*profile[j].x,profile[j].y,sin(b)*profile[j].x)
				var r := Vector3(cos(a)*profile[j+1].x,profile[j+1].y,sin(a)*profile[j+1].x)
				var t := Vector3(cos(b)*profile[j+1].x,profile[j+1].y,sin(b)*profile[j+1].x)
				var direction := Vector3(cos((a+b)*0.5),0,sin((a+b)*0.5))
				if j>=6: direction = -direction
				if j in [0,5,8]: direction = Vector3.UP
				var tone: Color = tint*lerpf(0.78,1.08,float(j)/9.0)*(0.93+0.07*sin(a*3.0))
				Art.face(st,p,q,r,tone,direction)
				Art.face(st,q,t,r,tone,direction)
		if planted:
			for i in range(18):
				var a: float = float(i)*TAU/18.0
				var b: float = float(i+1)*TAU/18.0
				var y: float = height*0.82
				Art.face(st,Vector3(0,y,0),Vector3(cos(a)*radius*0.85,y,sin(a)*radius*0.85),Vector3(cos(b)*radius*0.85,y,sin(b)*radius*0.85),Color("#4e4435"),Vector3.UP)
		pottery[key] = st.commit()
	var mesh := MeshInstance3D.new()
	mesh.mesh = pottery[key]
	anchor.add_child(mesh)
	if planted:
		var foliage := Node3D.new()
		foliage.position.y = height*0.82
		anchor.add_child(foliage)
		plant(foliage,"shrub1",0.39,1.2)

static func yard(model: Node3D) -> void:
	# Fixed clusters, all against the rear wall or inside the tree planting bed.
	# No new physical volumes or interaction targets.
	for name in ["WallGrowthA","WallGrowthB","TreeUnderstory","TreeSapling","CornerGrowth"]:
		var node := model.get_node(name) as Node3D
		var spec: Array = {"WallGrowthA":["shrub1",1.35,0.5],"WallGrowthB":["shrub2",1.30,1.9],"TreeUnderstory":["shrub0",1.1,2.5],"TreeSapling":["banana",1.20,0.7],"CornerGrowth":["shrub2",1.28,3.8]}[name]
		plant(node,spec[0],spec[1],spec[2])
	# Used domestic bin, deliberately kept within the existing chair's blocked footprint.
	var bin := model.get_node("ServiceBin") as Node3D
	Realistic.fit(bin,"metal_trash_can",Vector3(0.37,0.48,0.37),0.3,false,true)
	vessel(model.get_node("PlanterA"),0.22,0.32,Color("#987357"),true)
	vessel(model.get_node("PlanterB"),0.16,0.24,Color("#7f7862"),true)
	vessel(model.get_node("WashBucket"),0.18,0.29,Color("#526e78"),false)
