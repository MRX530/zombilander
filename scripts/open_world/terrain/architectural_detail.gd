extends Node3D
## Shared facade kit. All pieces grouped into a bounded set of MultiMeshes;
## decorative relief does not alter parcel or collision geometry.
const Public = preload("res://scripts/open_world/terrain/public_facades.gd")
const Sites = preload("res://scripts/open_world/generation/exploration_sites.gd")
const Architecture = preload("res://scripts/open_world/generation/building_architecture.gd")
const Abandonment = preload("res://scripts/open_world/terrain/abandonment.gd")
const Photo = preload("res://scripts/open_world/terrain/photographic_surfaces.gd")
static var cube: BoxMesh
static var materials: Dictionary = {}
static var ivy_material: StandardMaterial3D
var groups: Dictionary = {}
var part_count: int = 0
const PALETTE := {"trim":Color("#a9a18d"),"wood":Color("#79664f"),"metal":Color("#646c66"),"dark":Color("#353c38"),"cement":Color("#85857b"),"brick":Color("#786356"),"glass":Color("#536764"),"damp":Color("#676d59"),"repair":Color("#948779"),"ochre":Color("#aa8456"),"sage":Color("#648d7a"),"rust":Color("#9b6852"),"slate":Color("#687b80"),"stone":Color("#b4a995")}
static func material(key: String) -> Material:
	if materials.has(key): return materials[key]
	var tint: Color = PALETTE[key]
	var tex: String = {"trim":"plaster_worn","wood":"wood_planks","metal":"metal","cement":"plaster_worn","brick":"brick","damp":"plaster_worn","repair":"brick","ochre":"metal","sage":"metal","rust":"metal","slate":"metal","stone":"plaster_worn"}.get(key,"")
	var value: StandardMaterial3D = Photo.architecture(tex,tint,1.4) if tex!="" else null
	if value==null:
		value = StandardMaterial3D.new()
		value.albedo_color = tint
		value.roughness = 0.93
	materials[key] = value
	return value

func piece(key: String,at: Vector3,size: Vector3,yaw: float = 0.0,pitch: float = 0.0,roll: float = 0.0) -> void:
	if part_count>=150: return
	if not groups.has(key): groups[key] = []
	var part_basis: Basis = Basis(Vector3.UP,yaw)*Basis.from_scale(size) if pitch==0.0 else Basis(Vector3.RIGHT,pitch)*Basis.from_scale(size)
	if roll!=0.0: part_basis = Basis(Vector3.UP,yaw)*Basis(Vector3.BACK,roll)*Basis.from_scale(size)
	groups[key].append(Transform3D(part_basis,at))
	part_count += 1

func opening(x: float,y: float,z: float,w: float,h: float,grille: bool) -> void:
	var rim: float = 0.065
	for s in [-1.0,1.0]:
		piece("trim",Vector3(x+s*(w*0.5+rim*0.5),y,z),Vector3(rim,h+2.0*rim,0.09))
		piece("wood",Vector3(x,y+s*(h*0.5+rim*0.5),z),Vector3(w,rim,0.09))
	piece("cement",Vector3(x,y-h*0.5-0.10,z+0.04),Vector3(w+0.25,0.09,0.21))
	piece("dark",Vector3(x,y,z+0.045),Vector3(0.035,h,0.035))
	piece("dark",Vector3(x,y,z+0.045),Vector3(w,0.035,0.035))
	if grille:
		for i in range(1,5):
			piece("metal",Vector3(x-w*0.5+w*float(i)/5.0,y,z+0.085),Vector3(0.022,h,0.028))

func sign_text(value: String,at: Vector3,width: float,height: float) -> void:
	var label := Label3D.new()
	label.text = value
	label.position = at
	label.font_size = 48
	label.pixel_size = minf(height/48.0,width/(maxi(1,value.length())*29.0))
	label.modulate = Color("#eee4cb")
	label.outline_size = 1
	label.double_sided = false
	add_child(label)
	set_meta("landmark_sign",value)

func arch_ring(at: Vector3,radius: float,thickness: float,yaw: float) -> void:
	# A segmented voussoir ring, each stone following the arch tangent.
	for i in range(12):
		var angle: float = (i+0.5)*PI/12.0
		var center := Vector3(cos(angle),sin(angle),0)*(radius+thickness*0.5)
		piece("stone",at+center.rotated(Vector3.UP,yaw),Vector3((radius+thickness*0.5)*PI/12.0*0.98,thickness,0.11),yaw,0.0,angle+PI*0.5)

func arch_window(at: Vector3,width: float,straight: float,yaw: float) -> void:
	var depth := Vector3(0,0,0.06).rotated(Vector3.UP,yaw)
	piece("dark",at+Vector3.UP*straight*0.5,Vector3(width,straight,0.065),yaw)
	for s in [-1.0,1.0]:
		var x := Vector3(s*(width*0.5+0.065),straight*0.5,0).rotated(Vector3.UP,yaw)
		piece("stone",at+x+depth,Vector3(0.13,straight,0.10),yaw)
	piece("glass",at+Vector3.UP*straight*0.5+depth,Vector3(width-0.12,straight-0.08,0.05),yaw)
	for i in range(6):
		var x: float = (i+0.5)*width/6.0-width*0.5
		var rise: float = sqrt(maxf(0.0,width*width*0.25-x*x))
		piece("dark",at+Vector3(x,straight+rise*0.5,0).rotated(Vector3.UP,yaw),Vector3(width/6.0+0.003,rise,0.07),yaw)
	arch_ring(at+Vector3.UP*straight,width*0.5,0.13,yaw)
	piece("metal",at+Vector3.UP*straight*0.5+depth*1.5,Vector3(0.045,straight,0.05),yaw)

func setup(data: Dictionary,canonical: bool) -> void:
	var profile: Dictionary = Architecture.describe(data)
	var w: float = profile.width
	var d: float = profile.depth
	var h: float = profile.wall_height
	var kind: String = data.kind
	var style: int = posmod(hash(data.id),6)
	if not canonical: rotation.y = profile.yaw
	if kind in ["church","school"]:
		Public.decorate(self,data,profile)
		finish_batches()
		return
	var z: float = d*0.5+0.045
	var door: Vector2 = profile.door
	# No visual obstruction across the entrance. Frame, hinges, threshold.
	for s in [-1.0,1.0]:
		piece("trim",Vector3(s*(door.x*0.5+0.055),door.y*0.5,z),Vector3(0.11,door.y,0.10))
		for y in [0.35,door.y-0.40]:
			piece("metal",Vector3(s*(door.x*0.5+0.015),y,z+0.06),Vector3(0.07,0.14,0.035))
	piece("trim",Vector3(0,door.y+0.055,z),Vector3(door.x+0.22,0.11,0.12))
	piece("cement",Vector3(0,0.035,z+0.06),Vector3(door.x+0.25,0.07,0.25))
	if kind in ["shop","warehouse","clinic"]:
		Public.decorate(self,data,profile)
		set_meta("weathered_facades",true)
		finish_batches()
		return
	if profile.paired:
		for s in [-1.0,1.0]:
			opening(s*float(profile.window_offset),profile.window_y,z,profile.window_width,profile.window_height,style%2==0)
			if profile.upper_windows: opening(s*float(profile.window_offset),3.9,z,profile.window_width,profile.window_height,false)
	# Plinth, expansion joints, corner pilasters and rainwater downpipes.
	for s in [-1.0,1.0]:
		piece("cement",Vector3(s*(w*0.5-0.13),h*0.5,z),Vector3(0.19,h-0.04,0.085))
		piece("metal",Vector3(s*(w*0.5-0.27),h*0.5,z+0.10),Vector3(0.075,h-0.20,0.075))
		for y in [0.45,h*0.5,h-0.45]:
			piece("dark",Vector3(s*(w*0.5-0.27),y,z+0.10),Vector3(0.12,0.05,0.10))
		var wing: float = (w-door.x)*0.5
		piece("cement",Vector3(s*(door.x+wing)*0.5,0.14,z),Vector3(wing,0.28,0.075))
		piece("trim",Vector3(s*(w*0.5+0.035),h-0.17,0),Vector3(0.10,0.15,d))
		for i in range(1,5):
			piece("cement",Vector3(s*(w*0.5+0.035),0.30,-d*0.5+d*float(i)/5),Vector3(0.065,0.30,0.07))
	piece("trim",Vector3(0,h-0.17,z),Vector3(w,0.15,0.12))
	# Bounded architectural relief: louvered vents and shallow canopy ribs.
	if kind in ["shop","warehouse"]:
		var vent_y: float = minf(h-0.45,door.y+0.45)
		for s in [-1.0,1.0]:
			var x: float = s*w*0.34
			piece("dark",Vector3(x,vent_y,z),Vector3(0.64,0.36,0.045))
			for i in range(5):
				piece("metal",Vector3(x,vent_y-0.14+float(i)*0.07,z+0.035),Vector3(0.61,0.028,0.07))
	elif kind=="house":
		for i in range(7):
			piece("wood",Vector3((float(i)-3.0)*minf(w/9.0,0.55),h-0.12,z+0.07),Vector3(0.11,0.15,0.19))
	# On larger buildings the old flat shop walls receive separate shutters,
	# utility conduit and display surrounds without covering the main entrance.
	if kind=="shop":
		for s in [-1.0,1.0]:
			var x: float = s*w*0.32
			piece("metal",Vector3(x,2.45,z+0.08),Vector3(minf(w*0.20,1.2),0.16,0.16))
			for i in range(5):
				piece("metal",Vector3(x,2.33-float(i)*0.065,z+0.10),Vector3(minf(w*0.20,1.2),0.035,0.10))
		piece("dark",Vector3(0,h-0.48,z),Vector3(w*0.65,0.31,0.10))
	elif kind=="warehouse":
		for s in [-1.0,1.0]:
			var x: float = s*w*0.32
			piece("metal",Vector3(x,0.94,z+0.03),Vector3(0.52,0.92,0.10))
			for i in range(6):
				piece("dark",Vector3(x,0.58+float(i)*0.13,z+0.09),Vector3(0.46,0.032,0.035))
	# Flat-roof coping and drain channels; all additions stay in the existing silhouette.
	if profile.flat:
		for s in [-1.0,1.0]:
			piece("cement",Vector3(s*(w*0.5-0.12),float(profile.height)+0.18,0),Vector3(0.18,0.10,d))
			piece("cement",Vector3(0,float(profile.height)+0.18,s*(d*0.5-0.12)),Vector3(w,0.10,0.18))
	var landmark: Dictionary = Sites.profile(data)
	if not landmark.is_empty() and not str(landmark.sign).is_empty():
		var sign_y: float = minf(h-0.35,maxf(door.y+0.30,h-0.52))
		var sign_width: float = minf(w*0.68,3.6)
		piece("dark",Vector3(0,sign_y,z+0.14),Vector3(sign_width,0.42,0.09))
		var sign_label := Label3D.new()
		sign_label.text = landmark.sign
		sign_label.position = Vector3(0,sign_y,z+0.20)
		sign_label.font_size = 48
		sign_label.pixel_size = minf(0.006,sign_width/(float(str(landmark.sign).length())*29.0))
		sign_label.modulate = Color("#d6d0b8")
		sign_label.outline_size = 1
		sign_label.double_sided = false
		add_child(sign_label)
		set_meta("landmark_sign",landmark.sign)
	# Residential side relief is visual-only. Vents are not interactable windows.
	if kind=="house" and profile.paired:
		# A deep roofed porch reads at the gameplay camera distance. All
		# supports are cantilevered, so the door and yard remain traversable.
		var awning_y: float = minf(h-0.12,door.y+0.32)
		var canopy_width: float = minf(w-0.45, maxf(door.x+0.65,w*(0.78 if style%3==0 else 0.56)))
		var projection: float = [0.90,0.70,0.48][style%3]
		var tilt: float = [0.10,0.22,0.15][style%3]
		var finish: String = ["sage","rust","slate"][style%3]
		piece(finish,Vector3(0,awning_y,z+projection*0.5),Vector3(canopy_width,0.095,projection),0.0,tilt)
		piece("trim",Vector3(0,awning_y-sin(tilt)*projection*0.5-0.05,z+projection),Vector3(canopy_width+0.04,0.13,0.09))
		for side in [-1.0,1.0]:
			var bx: float = side*(canopy_width*0.5-0.14)
			piece("metal",Vector3(bx,awning_y-0.13,z+projection*0.40),Vector3(0.065,0.065,projection*0.76),0.0,-0.34)
			piece("dark",Vector3(bx,awning_y-0.27,z+0.035),Vector3(0.11,0.30,0.065))
		# Raised sheet ribs and front gutter give a complete roof edge.
		for i in range(1,ceili(canopy_width/0.34)):
			var at: float = -canopy_width*0.5+i*canopy_width/ceili(canopy_width/0.34)
			piece(finish,Vector3(at,awning_y+0.06,z+projection*0.5),Vector3(0.032,0.045,projection),0.0,tilt)
		set_meta("scene09_canopy_projection",projection)
		set_meta("residential_shade_style",style%3)
		for side in [-1.0,1.0]:
			var wx: float = side*(w*0.5+0.045)
			var wz: float = -d*0.20 if style%2==0 else d*0.22
			var vent_y: float = minf(h-0.50,1.75)
			piece("trim",Vector3(wx,vent_y,wz),Vector3(0.075,0.88,1.25))
			piece("dark",Vector3(wx+side*0.045,vent_y,wz),Vector3(0.04,0.72,1.08))
			for i in range(7):
				piece("wood" if style%2==0 else "metal",Vector3(wx+side*0.085,vent_y-0.30+float(i)*0.10,wz),Vector3(0.055,0.065,1.05))
			piece("cement",Vector3(wx+side*0.06,vent_y-0.48,wz),Vector3(0.15,0.09,1.34))
			for end in [-1.0,1.0]:
				piece("trim",Vector3(wx,h*0.5,end*(d*0.5-0.13)),Vector3(0.085,h-0.05,0.19))
			piece("cement",Vector3(wx,0.16,0),Vector3(0.07,0.30,d-0.10))
		set_meta("residential_side_relief",true)
	# Side and rear walls need readable weathering from the isometric camera.
	# Keep every mark shallow, outside existing openings; no solid geometry.
	if kind in ["house","shop","warehouse"]:
		for side in [-1.0,1.0]:
			var wall_x: float = side*(w*0.5+0.012)
			for i in range(4):
				var along: float = -d*0.37+float(i)*d*0.22
				var rise: float = 0.18+0.10*float(posmod(style+i,4))
				piece("damp",Vector3(wall_x,rise*0.5,along),Vector3(0.018,rise,d*0.19))
			if style%3!=0:
				var at: float = -d*0.26 if style%2==0 else d*0.21
				piece("metal",Vector3(wall_x+side*0.045,h*0.60,at),Vector3(0.09,0.48,0.46))
				piece("dark",Vector3(wall_x+side*0.10,h*0.60,at),Vector3(0.02,0.25,0.28))
				piece("metal",Vector3(wall_x+side*0.036,h*0.28,at),Vector3(0.055,h*0.54,0.055))
			if style%3==1:
				piece("repair",Vector3(wall_x,0.77,-d*0.22),Vector3(0.022,0.64,minf(1.25,d*0.22)))
		set_meta("weathered_facades",true)
	if kind=="house":
		add_ivy(w,d,h,style)
		if profile.paired: Abandonment.facade(self,profile,style)
	finish_batches()

## Leaf geometry follows two wall corners. No collision or new resource nodes.
func add_ivy(w: float,d: float,h: float,style: int) -> void:
	if ivy_material==null:
		ivy_material = StandardMaterial3D.new()
		ivy_material.vertex_color_use_as_albedo = true
		ivy_material.cull_mode = BaseMaterial3D.CULL_DISABLED
		ivy_material.roughness = 0.94
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(ivy_material)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([w,d,h,style])
	for side in [-1.0,1.0]:
		var length: float = minf(h*0.78,2.6)
		var along: float = -d*0.40 if style%2==0 else d*0.39
		for i in range(62):
			var y: float = rng.randf_range(0.13,length)
			var z: float = along+sin(y*3.5+style)*0.20+rng.randf_range(-0.45,0.45)*(1.0-y/length*0.55)
			var center := Vector3(side*(w*0.5+0.055+rng.randf_range(0,0.035)),y,z)
			var radius: float = rng.randf_range(0.12,0.21)
			var color: Color = [Color("#49613c"),Color("#607644"),Color("#374b2d"),Color("#7a8250")][i%4]
			var v := Vector3(0,cos(i*2.4),sin(i*2.4))*radius
			var cross := Vector3(0,-v.z,v.y)*0.72
			var peak := center+Vector3(side*0.04,0,0)
			for points in [[center-v,center-cross,peak],[center-cross,center+v,peak],[center+v,center+cross,peak],[center+cross,center-v,peak]]:
				for point in points:
					st.set_color(color)
					st.set_normal(Vector3(side,0.2,0).normalized())
					st.add_vertex(point)
	var node := MeshInstance3D.new()
	node.name = "FacadeIvy"
	node.mesh = st.commit()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)

func finish_batches() -> void:
	if cube==null: cube = BoxMesh.new()
	for key in groups:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = cube
		mm.instance_count = groups[key].size()
		for i in range(mm.instance_count): mm.set_instance_transform(i,groups[key][i])
		var batch := MultiMeshInstance3D.new()
		batch.multimesh = mm
		batch.material_override = material(key)
		batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(batch)
	groups.clear()
	set_meta("architecture_detail_parts",part_count)
