extends Node3D
## Modular prototypes for the next layout. Geometry and solid volumes share the
## same parameters. Existing settlement classes continue to use their own profile.
const Photo = preload("res://scripts/open_world/terrain/photographic_surfaces.gd")
const ScaleSpec = preload("res://scripts/open_world/scale/scale_spec.gd")
const Roadside = preload("res://scripts/open_world/terrain/roadside_visual.gd")
const Nature = preload("res://scripts/open_world/terrain/scenery_assets.gd")
const Abandonment = preload("res://scripts/open_world/terrain/abandonment.gd")
const ResidentialRoofs = preload("res://scripts/open_world/terrain/residential_roofs.gd")
const Character = preload("res://scripts/character_visual.gd")
const UNIT = Vector3.ONE
const GLASS = Color("#263c42")
const TRIM = Color("#d9cba7")
const PAINT = Color("#d3c3a1")
static var mats: Dictionary = {}
static var cube: BoxMesh
static var roof_finishes: Dictionary = {}
static var painted_walls: Dictionary = {}
static var timber_walls: Dictionary = {}
var dimensions: Vector3
var kind: String
var variant: int
var collision: StaticBody3D
var body_solid_count: int = 0
var world_detail: Node3D

func set_world_detail(enabled: bool) -> void:
	if is_instance_valid(world_detail): world_detail.visible = enabled and not get_meta("authored_house_model",false) and not get_meta("two_storey_preview",false)

static func painted_wall(tint: Color) -> Material:
	if painted_walls.has(tint): return painted_walls[tint]
	var source: Texture2D = Photo.architecture_texture("plaster_worn","albedo")
	if source==null: return Photo.architecture("plaster_worn",tint,2.0)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/residential_paint.gdshader")
	mat.set_shader_parameter("paint",tint)
	mat.set_shader_parameter("plaster",source)
	painted_walls[tint] = mat
	return mat

static func timber_wall(tint: Color) -> Material:
	if timber_walls.has(tint): return timber_walls[tint]
	var source: Texture2D = Photo.architecture_texture("wood_planks","albedo")
	if source==null: return painted_wall(tint)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/weathered_clapboard.gdshader")
	mat.set_shader_parameter("paint",tint)
	mat.set_shader_parameter("timber",source)
	timber_walls[tint] = mat
	return mat

func apply_world_finish() -> void:
	for child in get_children():
		var mesh := child as MeshInstance3D
		if mesh==null or not mesh.material_override is StandardMaterial3D: continue
		var tint: Color = mesh.material_override.albedo_color
		if tint==GLASS: continue
		# A bounded palette of faded Caribbean exterior paints, based on the
		# existing lot ID. Do not alter the scale prototype or dimensions.
		if kind=="house" and has_meta("building_id") and mesh.mesh==cube and mesh.scale.y>1.6 and minf(mesh.scale.x,mesh.scale.z)<0.3:
			tint = [Color("#c3b697"),Color("#8ba89e"),Color("#b89b81"),Color("#a9ad87"),Color("#b99a94")][posmod(hash(get_meta("building_id")),5)]
			var timber: bool = posmod(hash(get_meta("building_id")),5)!=3
			var paint: Material = timber_wall(tint.lerp(Color("#8b7158"),0.48)) if timber else painted_wall(tint)
			if paint!=null:
				mesh.material_override = paint
				continue
		# Reuse folded metal roof geometry for the church, including its tower
		# cap. Only visuals change; retain the original structural colliders.
		if kind=="church" and (mesh.mesh is PrismMesh or tint==Color("#726b51")):
			var nave: bool = mesh.mesh is PrismMesh
			var size: Vector3 = mesh.mesh.size if nave else mesh.scale
			var authored := ResidentialRoofs.roof(Vector3(size.z,size.y,size.x) if nave else size,3 if nave else 1,false)
			if authored!=null:
				authored.position = mesh.position-Vector3.UP*size.y*0.5
				if nave: authored.rotation.y = PI*0.5
				authored.set_meta("public_roof",true)
				add_child(authored)
				remove_child(mesh)
				mesh.free()
				continue
		if kind=="house" and mesh.mesh is PrismMesh:
			var size: Vector3 = mesh.mesh.size
			var roof_style: int = ResidentialRoofs.style_for(str(get_meta("building_id","")))
			var roof_size := size+Vector3(0.40,0,0.40)
			var authored := ResidentialRoofs.roof(roof_size,roof_style)
			if authored==null: authored = Nature.fit("roof",roof_size)
			if authored!=null:
				authored.position = mesh.position-Vector3.UP*size.y*0.5
				authored.set_meta("roof_style",ResidentialRoofs.NAMES[roof_style])
				set_meta("residential_roof_style",ResidentialRoofs.NAMES[roof_style])
				set_meta("scene09_eave_overhang",0.20)
				Abandonment.roof_patch(authored,str(get_meta("building_id")))
				for i in range(authored.mesh.get_surface_count() if roof_style==0 else 0):
					var original = authored.mesh.surface_get_material(i)
					if not original is StandardMaterial3D: continue
					if not roof_finishes.has(original):
						var weathered = original.duplicate() as StandardMaterial3D
						weathered.albedo_color *= Color("#928e80")
						weathered.roughness = 0.96
						weathered.metallic_specular = 0.10
						roof_finishes[original] = weathered
					authored.set_surface_override_material(i,roof_finishes[original])
				add_child(authored)
				remove_child(mesh)
				mesh.free()
				continue
		var surface: String = "plaster_worn"
		if mesh.mesh is PrismMesh: surface = "wood_planks" if kind=="house" else "metal"
		elif mesh.scale.y<0.40: surface = "metal" if kind=="warehouse" else "plaster_worn"
		var material = Photo.architecture(surface,tint.lightened(0.12),2.0)
		if material!=null: mesh.material_override = material

	if kind=="house" and has_meta("building_id"):
		recess_house_windows()
	prepare_static_batches()

# Only generated, static unit boxes are eligible. Authored roofs, child
# hierarchies, scripts, per-surface overrides and interaction stay independent.
var static_batch_originals:Array[MeshInstance3D]=[]
var static_batches:Array[MultiMeshInstance3D]=[]

# Experimental shadow policy: only small, non-structural box meshes.
# No geometry, material, collision or visibility changes. Reversible for A/B.
var secondary_shadow_originals:Dictionary={}

func set_secondary_shadows(enabled:bool,limit:float=0.8)->int:
	for part in secondary_shadow_originals:
		if is_instance_valid(part):
			part.cast_shadow=secondary_shadow_originals[part]
	secondary_shadow_originals.clear()
	if enabled:return 0
	for child in find_children("*","MeshInstance3D",true,false):
		var part:=child as MeshInstance3D
		if not part.mesh is BoxMesh or part.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:continue
		if part.has_meta("roof_style") or part.has_meta("public_roof") or part.has_meta("wall_support") or part.has_meta("scene09_wall_panel"):continue
		var label:String=String(part.name).to_lower()
		var protected:bool=false
		for token in ["roof","techo","ceiling","wall","pared","door","puerta","floor","foundation","column","stair","escalera","beam"]:
			if token in label:protected=true;break
		if protected:continue
		var extent:Vector3=part.get_aabb().size*part.global_transform.basis.get_scale().abs()
		var axes:Array[float]=[extent.x,extent.y,extent.z]
		axes.sort()
		# Exclude slabs, broad panels and every full-height structural piece.
		if axes[2]>limit or axes[1]>0.45 or axes[0]>0.18:continue
		secondary_shadow_originals[part]=part.cast_shadow
		part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return secondary_shadow_originals.size()

func prepare_static_batches()->void:
	if not static_batches.is_empty():return
	var groups:Dictionary={}
	for child in get_children():
		var part:=child as MeshInstance3D
		if part==null or part.mesh!=cube or not part.visible or part.get_child_count()!=0 or part.get_script()!=null:continue
		if part.material_override==null or part.material_overlay!=null or part.transparency!=0.0:continue
		if part.get_surface_override_material(0)!=null:continue
		var material:Material=part.material_override
		if material is ShaderMaterial and material.shader not in [preload("res://shaders/residential_paint.gdshader"),preload("res://shaders/weathered_clapboard.gdshader")]:continue
		if not material is StandardMaterial3D and not material is ShaderMaterial:continue
		# Keep roof/ceiling pieces separately addressable.
		if part.scale.y<0.35 and part.position.y>2.0:continue
		var key:Array=[material,part.cast_shadow,part.layers]
		if not groups.has(key):groups[key]=[]
		groups[key].append(part)
	for key in groups:
		var parts:Array=groups[key]
		if parts.size()<2:continue
		var mm:=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.mesh=cube
		mm.instance_count=parts.size()
		var bounds:=AABB()
		for i in range(parts.size()):
			var part:MeshInstance3D=parts[i]
			mm.set_instance_transform(i,part.transform)
			var box:AABB=part.transform*part.get_aabb()
			bounds=box if i==0 else bounds.merge(box)
			part.set_meta("c7_static_batched",true)
			static_batch_originals.append(part)
		mm.custom_aabb=bounds
		var batch:=MultiMeshInstance3D.new()
		batch.name="StaticArchitectureBatch"
		batch.multimesh=mm
		batch.material_override=key[0]
		batch.cast_shadow=key[1]
		batch.layers=key[2]
		add_child(batch)
		static_batches.append(batch)
	set_static_batching(true)

func set_static_batching(enabled:bool)->void:
	for original in static_batch_originals:
		original.visible=not enabled
	for batch in static_batches:
		batch.visible=enabled


## Rebuild each visual front wing around its windows. Keep the original wall
## collider and rear layer: these are recesses, not new navigable openings.
func recess_house_windows() -> void:
	var front_z: float = dimensions.z*0.5
	var width: float = dimensions.x*0.23
	var height: float = 0.86
	var count: int = 0
	for child in get_children():
		var wall := child as MeshInstance3D
		if wall==null or wall.mesh!=cube: continue
		if absf(wall.position.z-(front_z-0.12))>0.001 or absf(wall.scale.z-0.24)>0.001 or wall.scale.x<width+0.12 or wall.scale.y<2.2: continue
		var center: float = signf(wall.position.x)*dimensions.x*0.27
		var low: float = wall.position.x-wall.scale.x*0.5
		var high: float = wall.position.x+wall.scale.x*0.5
		var left: float = center-width*0.5
		var right: float = center+width*0.5
		if left<=low or right>=high: continue
		var material: Material = wall.material_override
		var top: float = wall.scale.y
		var levels: Array[float] = [1.55]
		if top>4.33: levels.append(3.9)
		window_wall_panel(low,left,0.0,top,front_z,0.24,material)
		window_wall_panel(right,high,0.0,top,front_z,0.24,material)
		var y: float = 0.0
		for level in levels:
			window_wall_panel(left,right,y,level-height*0.5,front_z,0.24,material)
			window_wall_panel(left,right,level-height*0.5,level+height*0.5,front_z-0.095,0.145,material)
			y = level+height*0.5
			count += 1
		window_wall_panel(left,right,y,top,front_z,0.24,material)
		remove_child(wall)
		wall.free()
	# The dark panes sit against the back of the recess, not in front of the
	# wall. The original facade frame is retained as the outer surround.
	for child in get_children():
		var pane := child as MeshInstance3D
		if pane==null or pane.mesh!=cube or not pane.material_override is StandardMaterial3D: continue
		if pane.material_override.albedo_color==GLASS and absf(pane.position.z-front_z-0.013)<0.001:
			pane.position.z = front_z-0.080
	set_meta("scene09_recessed_windows",count)

func window_wall_panel(x0: float,x1: float,y0: float,y1: float,front: float,thickness: float,material: Material) -> void:
	if x1-x0<0.001 or y1-y0<0.001: return
	var node := add_mesh(cube,Vector3((x0+x1)*0.5,(y0+y1)*0.5,front-thickness*0.5),Color.WHITE)
	node.scale = Vector3(x1-x0,y1-y0,thickness)
	node.material_override = material
	node.set_meta("scene09_wall_panel",true)

func setup(spec: ScaleSpec,role: String,index: int = 0) -> void:
	kind = role
	variant = index
	dimensions = spec.dimensions(kind,variant)
	collision = StaticBody3D.new()
	collision.name = "SolidVolumes"
	add_child(collision)
	match kind:
		"player":
			var model := Character.new()
			add_child(model)
			model.configure(false)
			if is_instance_valid(model.bat): model.bat.hide()
			if is_instance_valid(model.imported_weapon): model.imported_weapon.hide()
			model.reset_actor_pose()
			model.set_frozen(true)
			var capsule := CapsuleShape3D.new()
			capsule.radius = dimensions.x*0.5
			capsule.height = dimensions.y
			make_collision(capsule,Vector3.UP*dimensions.y*0.5)
		"door","double_door": opening(dimensions)
		"auto","camioneta":
			var prop := Roadside.new()
			add_child(prop)
			prop.make_vehicle("sports" if kind=="auto" else "pickup",dimensions,1,kind=="auto")
			solid(dimensions,Vector3.UP*dimensions.y*0.5)
		"guagua": bus(dimensions)
		"tree":
			var tree := Nature.fit("tree",dimensions)
			if tree!=null: add_child(tree)
			else:
				block(Vector3(0,2.0,0),Vector3(0.5,4,0.5),Color("#5c4b39"))
				block(Vector3(0,5.5,0),Vector3(dimensions.x,5,dimensions.z),Color("#4d6640"))
			solid(Vector3(0.55,2.4,0.55),Vector3.UP*1.2)
		"fence","security_fence": fence(dimensions)
		"house": house(dimensions,spec)
		"shop": shop(dimensions,spec)
		"warehouse": warehouse(dimensions)
		"clinic": clinic(dimensions,spec)
		"school": school(dimensions,spec)
		"church": church(dimensions,spec)
	set_meta("declared_envelope_m",dimensions)

func opening(passage: Vector3) -> void:
	var frame := Color("#826748")
	for side in [-1,1]:
		block(Vector3(side*(passage.x*0.5+0.055),passage.y*0.5,0),Vector3(0.11,passage.y,passage.z),frame,true)
	block(Vector3(0,passage.y+0.055,0),Vector3(passage.x+0.22,0.11,passage.z),frame,true)
	# Open leaf, outside the clear width.
	block(Vector3(-passage.x*0.5-0.05,passage.y*0.47,passage.z+passage.x*0.21),Vector3(0.055,passage.y*0.94,passage.x*0.47),Color("#709187"))
	set_meta("passage_m",Vector2(passage.x,passage.y))

func fence(size: Vector3) -> void:
	var tint := Color("#97946e")
	for i in range(7):
		var x := lerpf(-size.x*0.5+0.045,size.x*0.5-0.045,float(i)/6)
		block(Vector3(x,size.y*0.5,0),Vector3(0.09,size.y,size.z),tint)
	for h in [0.28,0.76]:
		block(Vector3(0,size.y*h,0),Vector3(size.x,0.09,size.z*0.5),tint.darkened(0.14))
	solid(size,Vector3.UP*size.y*0.5)

func house(size: Vector3,spec: ScaleSpec) -> void:
	var wall := size.y*0.73
	var tinted: Color = [Color("#c6b68d"),Color("#a99479"),Color("#99b1ac"),Color("#b8a584"),Color("#a6ad8d")][variant%5]
	walls(size,wall,spec.dimensions("door"),tinted)
	gable(size,wall,Color("#8e5948"))
	for side in [-1,1]:
		plate(size,Vector3(side*size.x*0.27,1.55,0),Vector2(size.x*0.23,0.86),GLASS)
		if wall>4.3: plate(size,Vector3(side*size.x*0.27,3.9,0),Vector2(size.x*0.23,0.86),GLASS)
	band(size,0.30,0.25,tinted.darkened(0.22))

func shop(size: Vector3,spec: ScaleSpec) -> void:
	walls(size,size.y-0.24,spec.dimensions("double_door"),Color("#93aea0"))
	block(Vector3(0,size.y-0.12,0),Vector3(size.x,0.24,size.z),Color("#686f59"),true)
	for sign_value in [-1,1]:
		plate(size,Vector3(sign_value*size.x*0.29,1.46,0),Vector2(size.x*0.24,1.28),GLASS)
	band(size,2.58,0.31,Color("#a5573b"))
	if size.y>5: plate(size,Vector3(0,4.22,0),Vector2(size.x*0.70,0.74),GLASS)

func warehouse(size: Vector3) -> void:
	var wall := size.y*0.82
	var dock := Vector3(3.45,3.40,0.18)
	walls(size,wall,dock,Color("#7b8580"))
	gable(size,wall,Color("#546460"))
	for side in [-1,1]:
		plate(size,Vector3(side*size.x*0.31,2.0,0),Vector2(2.7,2.9),Color("#615c4c"))
		for line in range(7):
			plate(size,Vector3(side*size.x*0.31,0.79+line*0.33,0.014),Vector2(2.62,0.035),Color("#9a9276"))
	band(size,wall-0.43,0.33,Color("#b5a16e"))

func clinic(size: Vector3,spec: ScaleSpec) -> void:
	var wing := Vector3(size.x*0.27,size.y*0.69,size.z*0.88)
	for sign_value in [-1,1]:
		var x: float = sign_value*(size.x-wing.x)*0.5
		block(Vector3(x,wing.y*0.5,-(size.z-wing.z)*0.5),wing,Color("#98a49a"),true)
		for i in range(3):
			block(Vector3(x,i*0.93+1.16,wing.z-size.z*0.5+0.012),Vector3(wing.x*0.76,0.43,0.024),GLASS)
	var center := Vector3(size.x-wing.x*2.0,size.y,size.z)
	walls(center,size.y-0.26,spec.dimensions("double_door"),Color("#c2cbbb"))
	block(Vector3(0,size.y-0.13,0),Vector3(center.x,0.26,size.z),Color("#647367"),true)
	plate(center,Vector3(0,4.39,0),Vector2(1.85,0.46),Color("#a04d42"))
	plate(center,Vector3(0,4.39,0.006),Vector2(0.46,1.85),Color("#a04d42"))

func school(size: Vector3,spec: ScaleSpec) -> void:
	var wing := Vector3(size.x*0.29,size.y*0.72,size.z)
	for sign_value in [-1,1]:
		var x: float = sign_value*(size.x-wing.x)*0.5
		block(Vector3(x,wing.y*0.5,0),wing,Color("#c3a06c"),true)
		for i in range(3):
			block(Vector3(x+(i-1)*wing.x*0.27,1.75,size.z*0.5+0.012),Vector3(wing.x*0.22,1.05,0.024),GLASS)
	var center := Vector3(size.x-wing.x*2.0,size.y,size.z*0.54)
	walls(center,size.y-0.25,spec.dimensions("double_door"),Color("#a78050"),Vector3(0,0,-size.z*0.23))
	block(Vector3(0,size.y-0.125,-size.z*0.23),Vector3(center.x,0.25,center.z),Color("#72594b"),true)
	# Shaded arcade across the open forecourt.
	for i in range(4):
		block(Vector3((i-1.5)*center.x*0.25,1.45,size.z*0.37),Vector3(0.35,2.9,0.35),TRIM,true)
	block(Vector3(0,2.94,size.z*0.37),Vector3(center.x,0.21,size.z*0.22),Color("#87694e"),true)

func church(size: Vector3,spec: ScaleSpec) -> void:
	var nave := Vector3(size.x,size.y*0.57,size.z)
	walls(nave,nave.y*0.74,spec.dimensions("double_door"),Color("#d5c497"))
	gable(nave,nave.y*0.74,Color("#786354"))
	var tower := Vector3(size.x*0.24,size.y-0.73,size.z*0.24)
	var tx := -size.x*0.38
	var tz := size.z*0.38
	block(Vector3(tx,tower.y*0.5,tz),tower,TRIM,true)
	block(Vector3(tx,tower.y+0.365,tz),Vector3(tower.x,0.73,tower.z),Color("#726b51"),true)
	block(Vector3(tx,tower.y-1.22,tz+tower.z*0.5+0.014),Vector3(tower.x*0.44,1.72,0.028),GLASS)
	plate(nave,Vector3(0,nave.y*0.59,0),Vector2(0.28,1.68),Color("#745a3d"))
	plate(nave,Vector3(0,nave.y*0.66,0.01),Vector2(0.91,0.23),Color("#745a3d"))

func walls(size: Vector3,height: float,door: Vector3,tint: Color,origin := Vector3.ZERO) -> void:
	var depth := size.z*0.5-0.12
	var beyond := (size.x-door.x)*0.5
	for side in [-1,1]:
		block(origin+Vector3(side*(size.x*0.5-0.12),height*0.5,0),Vector3(0.24,height,size.z),tint,true)
		block(origin+Vector3(side*(door.x*0.5+beyond*0.5),height*0.5,depth),Vector3(beyond,height,0.24),tint,true)
	block(origin+Vector3(0,height*0.5,-depth),Vector3(size.x,height,0.24),tint,true)
	block(origin+Vector3(0,(height+door.y)*0.5,depth),Vector3(door.x,height-door.y,0.24),tint,true)

func gable(size: Vector3,wall: float,tint: Color) -> void:
	var roof := PrismMesh.new()
	roof.size = Vector3(size.x,size.y-wall,size.z)
	add_mesh(roof,Vector3(0,(size.y+wall)*0.5,0),tint)
	# This box protects the roof volume for navigation and overhead clearance.
	solid(Vector3(size.x,0.14,size.z),Vector3(0,wall+0.07,0))

func plate(size: Vector3,at: Vector3,extent: Vector2,tint: Color) -> void:
	block(Vector3(at.x,at.y,size.z*0.5+0.013+at.z),Vector3(extent.x,extent.y,0.026),tint)

func band(size: Vector3,y: float,height: float,tint: Color) -> void:
	plate(size,Vector3(0,y,0),Vector2(size.x,height),tint)

func bus(size: Vector3) -> void:
	var wheel_radius := 0.43
	var body_color := Color("#c1b582")
	block(Vector3(0,1.50,0),Vector3(size.x,1.95,size.z),body_color,true)
	block(Vector3(0,size.y-0.14,0),Vector3(size.x,0.28,size.z),Color("#ded4a4"),true)
	for side in [-1,1]:
		block(Vector3(side*(size.x*0.5-0.075),2.64,0),Vector3(0.15,0.68,size.z*0.96),GLASS)
		block(Vector3(side*(size.x*0.5-0.065),1.25,0),Vector3(0.13,0.19,size.z),Color("#47736e"))
		for i in range(7):
			block(Vector3(side*(size.x*0.5-0.027),2.64,(i-3)*1.17),Vector3(0.054,0.70,0.09),body_color)
		for z in [-size.z*0.31,size.z*0.32]:
			var wheel := CylinderMesh.new()
			wheel.top_radius = wheel_radius
			wheel.bottom_radius = wheel_radius
			wheel.height = 0.26
			wheel.radial_segments = 14
			var tyre := add_mesh(wheel,Vector3(side*(size.x*0.5-0.14),wheel_radius,z),Color("#2a2b29"))
			tyre.rotation.z = PI*0.5
		block(Vector3(side*size.x*0.34,0.89,size.z*0.5-0.035),Vector3(0.32,0.19,0.07),Color("#f5d87f"))
	block(Vector3(0,2.68,size.z*0.5-0.045),Vector3(size.x*0.90,0.72,0.09),GLASS)
	block(Vector3(0,1.98,size.z*0.5-0.032),Vector3(size.x*0.75,0.25,0.064),Color("#41635e"))

func block(at: Vector3,size: Vector3,tint: Color,solid_volume: bool = false) -> void:
	if size.x<=0 or size.y<=0 or size.z<=0: return
	if cube==null: cube = BoxMesh.new()
	var visual := add_mesh(cube,at,tint)
	visual.scale = size
	if solid_volume: solid(size,at)

func add_mesh(mesh: Mesh,at: Vector3,tint: Color) -> MeshInstance3D:
	if not mats.has(tint):
		var paint := StandardMaterial3D.new()
		paint.albedo_color = tint
		paint.roughness = 0.93
		mats[tint] = paint
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mats[tint]
	node.position = at
	add_child(node)
	return node

func solid(size: Vector3,at: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	make_collision(shape,at)

func make_collision(shape: Shape3D,at: Vector3) -> void:
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position = at
	collision.add_child(collider)
	body_solid_count += 1

func visual_bounds() -> AABB:
	var result := AABB()
	var found := false
	var inverse := global_transform.affine_inverse()
	for child in find_children("*","MeshInstance3D",true,false):
		var part := child as MeshInstance3D
		if part.mesh==null or (not part.is_visible_in_tree() and not (is_visible_in_tree() and part.get_meta("c7_static_batched",false))): continue
		var box := inverse*part.global_transform*part.get_aabb()
		result = result.merge(box) if found else box
		found = true
	return result
