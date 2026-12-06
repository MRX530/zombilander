extends RefCounted
## Visual-only three-lot pilot. All gameplay bodies, IDs and entrances are owned
## by the existing scale assembly. No changes to the rest of the town.
const Photo = preload("res://scripts/open_world/terrain/photographic_surfaces.gd")
const Assembly = preload("res://scripts/open_world/scale/scale_assembly.gd")
const Roofs = preload("res://scripts/open_world/terrain/residential_roofs.gd")
const Art = preload("res://scripts/open_world/terrain/vegetation_art.gd")
const Yard = preload("res://scripts/open_world/terrain/yard_dressing.gd")
const LOTS = ["building:-1:0:1","building:-1:0:3","building:0:0:0"]
static var cube: BoxMesh
static var cylinder: CylinderMesh
static var finish: Dictionary = {}
static var zinc: ShaderMaterial
static var facade_materials: Dictionary = {}
static var weathered_roof: ShaderMaterial
static var slab_material: ShaderMaterial

static func enabled(id: String) -> bool:
	return id in LOTS

static func mat(key: String,tint: Color,scale: float=1.0) -> Material:
	return Photo.architecture(key,tint,scale)

static func block(parent: Node3D,at: Vector3,size: Vector3,material: Material,roll: float=0.0) -> MeshInstance3D:
	if cube==null: cube=BoxMesh.new()
	var n:=MeshInstance3D.new()
	n.mesh=cube
	n.position=at
	n.scale=size
	n.rotation.z=roll
	n.material_override=material
	parent.add_child(n)
	return n

static func round_piece(parent: Node3D,at: Vector3,size: Vector3,material: Material) -> void:
	if cylinder==null:
		cylinder=CylinderMesh.new()
		cylinder.height=1.0
		cylinder.top_radius=0.5
		cylinder.bottom_radius=0.5
		cylinder.radial_segments=16
		cylinder.rings=1
	var n:=MeshInstance3D.new()
	n.mesh=cylinder
	n.position=at
	n.scale=size
	n.material_override=material
	parent.add_child(n)

static func bar(parent: Node3D,a: Vector3,b: Vector3,width: float,material: Material) -> void:
	var n:=block(parent,(a+b)*0.5,Vector3(width,width,a.distance_to(b)),material)
	n.basis=Basis.looking_at(b-a,Vector3.UP).scaled_local(Vector3(width,width,a.distance_to(b)))

static func paint(tint: Color) -> ShaderMaterial:
	if facade_materials.has(tint): return facade_materials[tint]
	var m:=ShaderMaterial.new()
	m.shader=preload("res://shaders/tropical_pilot_wall.gdshader")
	m.set_shader_parameter("paint",tint)
	m.set_shader_parameter("plaster",Photo.architecture_texture("plaster_worn","albedo"))
	m.set_shader_parameter("brick",Photo.architecture_texture("brick","albedo"))
	facade_materials[tint]=m
	return m

static func roof_material() -> ShaderMaterial:
	if weathered_roof==null:
		weathered_roof=ShaderMaterial.new()
		weathered_roof.shader=preload("res://shaders/tropical_pilot_roof.gdshader")
		weathered_roof.set_shader_parameter("weathering",Photo.architecture_texture("metal","albedo"))
	return weathered_roof

static func concrete_roof() -> ShaderMaterial:
	if slab_material==null:
		slab_material=ShaderMaterial.new()
		slab_material.shader=preload("res://shaders/tropical_pilot_slab.gdshader")
		slab_material.set_shader_parameter("concrete",Photo.architecture_texture("plaster_worn","albedo"))
	return slab_material

static func night_lamp(parent: Node3D,at: Vector3) -> void:
	var base: Material=mat("metal",Color("#55594f"),0.65)
	block(parent,at,Vector3(0.20,0.15,0.12),base)
	var lens:=StandardMaterial3D.new()
	lens.albedo_color=Color("#b7a47c")
	lens.emission_enabled=true
	lens.emission=Color("#b99b61")
	lens.emission_energy_multiplier=0.0
	block(parent,at+Vector3(0,-0.09,0.055),Vector3(0.14,0.035,0.11),lens)
	var light:=OmniLight3D.new()
	light.name="PorchLamp"
	light.position=at+Vector3(0,-0.18,0.18)
	light.omni_range=4.5
	light.omni_attenuation=1.1
	light.light_color=Color("#e0bb8c")
	light.light_energy=1.25
	light.shadow_enabled=false
	light.visible=false
	parent.add_child(light)
	light.add_to_group("tropical_pilot_lamps")
	light.set_meta("lens",lens)

static func update_lamps(tree: SceneTree,hour: float) -> void:
	var dusk: float=1.0-smoothstep(0.0,0.30,sin((hour-6.0)*PI/12.0))
	for light in tree.get_nodes_in_group("tropical_pilot_lamps"):
		light.visible=dusk>0.05
		light.light_energy=float(light.get_meta("lamp_energy",1.25))*dusk
		light.get_meta("lens").emission_energy_multiplier=dusk*0.65

static func tank(parent: Node3D,base: Vector3) -> void:
	var shell: Material=mat("metal",Color("#343b37"),0.85)
	var rim: Material=mat("metal",Color("#454b44"),0.85)
	var cement: Material=mat("plaster_worn",Color("#8b8879"),1.2)
	block(parent,base+Vector3.UP*0.075,Vector3(1.30,0.15,1.30),cement)
	round_piece(parent,base+Vector3.UP*0.66,Vector3(1.04,0.98,1.04),shell)
	for h in [0.24,0.43,0.66,0.89,1.08]:
		round_piece(parent,base+Vector3.UP*h,Vector3(1.08,0.055,1.08),rim)
	round_piece(parent,base+Vector3.UP*1.17,Vector3(0.89,0.13,0.89),shell)
	round_piece(parent,base+Vector3.UP*1.27,Vector3(0.36,0.08,0.36),rim)

static func roof_surface(parent: Node3D,size: Vector3,h: float) -> void:
	# Corrugated roof with a missing section at the eave. Each strip has a
	# raised rib and a finite cut edge; the dark cavity and rafters are real.
	var roof:=MeshInstance3D.new()
	roof.name="TropicalZincRoof"
	roof.position.y=h
	roof.set_meta("roof_style",Roofs.NAMES[2])
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(roof_material())
	var x: float=size.x*0.5+0.20
	var z: float=size.z*0.5+0.20
	var rise: float=size.y-h-0.04
	var count: int=ceili(z*2.0/0.23)
	for side in [-1.0,1.0]:
		for i in range(count):
			var broken: bool=side==1.0 and i>=count-10 and i<count-5
			var z0: float=lerpf(-z,z,float(i)/count)
			var z1: float=lerpf(-z,z,float(i+1)/count)
			var edge: float=x*(0.74+0.09*sin(i*2.4)) if broken else x
			for j in range(4):
				var u: float=[0.0,0.18,0.32,0.48,1.0][j]
				var v: float=[0.0,0.18,0.32,0.48,1.0][j+1]
				var ru: float=[0.0,0.035,0.035,0.0,0.0][j]
				var rv: float=[0.0,0.035,0.035,0.0,0.0][j+1]
				var a:=Vector3(0,rise+ru,lerpf(z0,z1,u))
				var b:=Vector3(side*edge,rise*(1.0-edge/x)+ru,lerpf(z0,z1,u))
				var c:=Vector3(side*edge,rise*(1.0-edge/x)+rv,lerpf(z0,z1,v))
				var d:=Vector3(0,rise+rv,lerpf(z0,z1,v))
				Roofs.quad(st,a,b,c,d,Vector3.UP)
				if broken: Roofs.quad(st,b,b-Vector3.UP*0.035,c-Vector3.UP*0.035,c,Vector3(side,0,0))
	var mesh:=st.commit()
	var attic:=SurfaceTool.new()
	attic.begin(Mesh.PRIMITIVE_TRIANGLES)
	attic.set_material(mat("plaster_worn",Color("#8e9181"),1.2))
	for side in [-1.0,1.0]:
		Roofs.triangle(attic,Vector3(-size.x*0.5,0,side*size.z*0.5),Vector3(size.x*0.5,0,side*size.z*0.5),Vector3(0,rise,side*size.z*0.5),Vector3(0,0,side))
	attic.commit(mesh)
	roof.mesh=mesh
	roof.set_meta("tropical_missing_sheets",5)
	roof.set_meta("tropical_roof_edge",x)
	roof.set_meta("tropical_roof_count",count)
	roof.set_meta("tropical_roof_depth",z)
	parent.add_child(roof)
	var dark: Material=mat("wood_planks",Color("#333931"),1.1)
	var timber: Material=mat("wood_planks",Color("#78674d"),0.8)
	block(parent,Vector3(0,h-0.035,0),Vector3(size.x,0.07,size.z),dark)
	for i in range(count-10,count-4,2):
		var zz: float=lerpf(-z,z,(float(i)+0.5)/count)
		bar(parent,Vector3(x*0.62,h+rise*0.38-0.075,zz),Vector3(x-0.08,h+0.02,zz),0.075,timber)
	block(parent,Vector3(0,h+rise+0.018,0),Vector3(0.16,0.08,z*2.0),roof_material())

static func storefront_label(parent: Node3D,at: Vector3,text: String,width: float,rotation_y: float=0.0) -> void:
	var n:=Label3D.new()
	n.text=text
	n.font_size=56
	n.pixel_size=minf(0.007,width/(float(text.length())*32.0))
	n.modulate=Color("#d6c8a6")
	n.outline_size=1
	n.double_sided=false
	n.position=at
	n.rotation.y=rotation_y
	parent.add_child(n)

static func dress(house: Node3D,lot: Dictionary) -> void:
	if not enabled(lot.id): return
	var size: Vector3=house.dimensions
	var index: int=LOTS.find(lot.id)
	var h: float=size.y*0.73 if index<2 else size.y-0.24
	var color: Color=[Color("#85978a"),Color("#b4a283"),Color("#788c94")][index]
	for child in house.get_children():
		if child is MeshInstance3D and (child.has_meta("scene09_wall_panel") or (child.scale.y>1.6 and minf(child.scale.x,child.scale.z)<0.30)):
			child.material_override=paint(color)
	if index==0:
		for child in house.get_children():
			if child.has_meta("roof_style"):
				house.remove_child(child)
				child.free()
				break
		# Metadata describes the actual new roof, not its former material.
		house.set_meta("residential_roof_style",Roofs.NAMES[2])
		house.set_meta("tropical_zinc",true)
	var detail:=Node3D.new()
	detail.name="TropicalDetails"
	house.add_child(detail)
	var concrete: Material=mat("plaster_worn",Color("#9a9584"),1.6)
	var iron: Material=mat("metal",Color("#434b46"),0.65)
	var wood: Material=mat("wood_planks",Color("#78634b"),0.9)
	var dark: Material=mat("metal",Color("#343c38"),0.7)
	if index==0:
		roof_surface(house,size,h)
	elif index==1:
		var reference_value: Node3D=house.get_node("ReferenceArchitecture")
		for batch in reference_value.get_children():
			for transform in batch.get_meta("scene15_transforms",[]):
				if transform.basis.x.length()>size.x and absf(transform.origin.y-(h+0.12))<0.001:
					batch.material_override=concrete_roof()
					break
		tank(detail,Vector3(size.x*0.28,h+0.24,-size.z*0.24))
	elif index==2:
		for child in house.get_children():
			if child is MeshInstance3D and absf(child.position.y-(size.y-0.12))<0.001 and child.scale.x>=size.x-0.01:
				child.material_override=concrete_roof()
		# Existing tank receives the lid and ribs; leave its original support.
		var base:=Vector3(size.x*0.26,size.y+0.18,-size.z*0.27)
		for y in [0.13,0.37,0.61,0.84]:
			round_piece(detail,base+Vector3.UP*y,Vector3(1.09,0.055,1.09),dark)
		round_piece(detail,base+Vector3.UP*0.99,Vector3(0.78,0.12,0.78),dark)
	# Deep window reveals, iron grille rails and louvres on the actual facade.
	if index in [1,2]: night_lamp(detail,Vector3(size.x*0.22,h-0.55,size.z*0.5+0.38))
	if index<2:
		for x in [-size.x*0.27,size.x*0.27]:
			var z: float=size.z*0.5+0.13
			var w: float=size.x*0.23
			for y in [1.20,1.88]:
				block(detail,Vector3(x,y,z),Vector3(w+0.06,0.035,0.045),iron)
			for i in range(1,7):
				var bx: float=x-w*0.5+w*float(i)/7.0
				block(detail,Vector3(bx,1.55,z),Vector3(0.027,0.78,0.034),iron)
			if index==0 and x<0:
				for j in range(3): block(detail,Vector3(x,1.30+0.23*j,z+0.045),Vector3(w+0.14,0.14,0.055),wood,[-0.11,0.08,-0.05][j])
		# Gallery columns are on the existing facade, not in the walkable apron.
		for side in [-1.0,1.0]:
			var bx: float=side*(size.x*0.5-0.20)
			block(detail,Vector3(bx,0.19,size.z*0.5+0.10),Vector3(0.40,0.38,0.36),concrete)
			block(detail,Vector3(bx,h-0.27,size.z*0.5+0.10),Vector3(0.37,0.15,0.34),concrete)
		# Side power service, mounted against the wall rather than floating.
		var xx: float=size.x*0.5+0.07
		block(detail,Vector3(xx,1.82,-size.z*0.16),Vector3(0.10,0.38,0.25),dark)
		block(detail,Vector3(xx+0.058,1.89,-size.z*0.16),Vector3(0.03,0.12,0.15),concrete)
		block(detail,Vector3(xx,2.25,-size.z*0.16),Vector3(0.055,0.63,0.055),iron)
	else:
		# Original Spanish storefront identity, separate from gameplay location IDs.
		var z: float=size.z*0.5+0.29
		block(detail,Vector3(0,h-0.46,z),Vector3(size.x*0.84,0.48,0.10),dark)
		storefront_label(detail,Vector3(0,h-0.46,z+0.06),"COLMADO LA ESQUINA",size.x*0.79)
		# Horizontal shutters sit to either side of the unchanged door opening.
		for side in [-1.0,1.0]:
			var bx: float=side*size.x*0.29
			for i in range(7): block(detail,Vector3(bx,0.96+i*0.14,z-0.10),Vector3(1.25,0.105,0.06),iron)
	# Replace flat sticker damage with material-integrated brick reveal. Retain
	# the original AbandonedFacade node for the deterministic data contract.
	if is_instance_valid(house.world_detail):
		var decal=house.world_detail.get_node_or_null("AbandonedFacade")
		if decal!=null: decal.hide()
		var ivy=house.world_detail.get_node_or_null("FacadeIvy")
		if ivy!=null: ivy.hide()
	# Rooted climbing vegetation hugs the two solid side walls; leave doors free.
	if index==1:
		var shrub:=MeshInstance3D.new()
		shrub.mesh=Art.mesh_for("shrub1")
		shrub.position=Vector3(size.x*0.5+0.32,-0.16,-size.z*0.33)
		shrub.scale=Vector3(0.85,1.75,1.05)
		detail.add_child(shrub)
	# Batch shared solid relief, preserving the three-dimensional silhouettes.
	var groups: Dictionary={}
	for child in detail.get_children():
		if not child is MeshInstance3D: continue
		var key: Array=[child.mesh,child.material_override]
		if not groups.has(key): groups[key]=[]
		groups[key].append(child.transform)
		detail.remove_child(child)
		child.free()
	for key in groups:
		var mm:=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.mesh=key[0]
		mm.instance_count=groups[key].size()
		for i in range(mm.instance_count): mm.set_instance_transform(i,groups[key][i])
		var b:=MultiMeshInstance3D.new()
		b.multimesh=mm
		b.material_override=key[1]
		detail.add_child(b)
	house.set_meta("tropical_pilot",index)

# The overhead service cable is bounded and anchored to a physical crossarm
# and a wall attachment. Never change a navigation or collision footprint.
static func service_wire(chunk: Node3D) -> void:
	var poles: Array[Node3D]=[]
	var houses: Array[Node3D]=[]
	for child in chunk.get_children():
		if child.has_meta("tropical_utility_pole"): poles.append(child)
		if child.has_meta("tropical_pilot"): houses.append(child)
	if poles.is_empty() or houses.is_empty(): return
	var pole: Node3D=poles[0]
	var home: Node3D=houses[0]
	for house in houses:
		if house.position.distance_squared_to(pole.position)<home.position.distance_squared_to(pole.position): home=house
	# This authored property has no verified service mast; disconnect only its drop.
	if home.get_meta("authored_house_model",false): return
	var relative: Vector3=home.transform.affine_inverse()*pole.position
	var size: Vector3=home.dimensions
	var at: Vector3
	if absf(relative.x)/size.x>absf(relative.z)/size.z:
		at=Vector3(signf(relative.x)*(size.x*0.5+0.075),minf(2.25,size.y*0.65),clampf(relative.z,-size.z*0.32,size.z*0.32))
	else:
		at=Vector3(clampf(relative.x,-size.x*0.32,size.x*0.32),minf(2.25,size.y*0.65),signf(relative.z)*(size.z*0.5+0.075))
	var start: Vector3=pole.transform*Vector3(0,pole.get_meta("tropical_pole_height")-0.21,0)
	var end: Vector3=home.transform*at
	if start.distance_to(end)>23.0 or start.distance_to(end)<2.0: return
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(mat("metal",Color("#343733"),0.7))
	for i in range(18):
		var a: float=float(i)/18.0
		var b: float=float(i+1)/18.0
		var p: Vector3=start.lerp(end,a)-Vector3.UP*sin(a*PI)*0.38
		var q: Vector3=start.lerp(end,b)-Vector3.UP*sin(b*PI)*0.38
		var side: Vector3=(q-p).cross(Vector3.UP).normalized()*0.016
		Roofs.quad(st,p-side,q-side,q+side,p+side,Vector3.UP)
		Roofs.quad(st,p-Vector3.UP*0.012,q-Vector3.UP*0.012,q+Vector3.UP*0.012,p+Vector3.UP*0.012,side.normalized())
	var wire:=MeshInstance3D.new()
	wire.mesh=st.commit()
	wire.name="TropicalServiceWire"
	wire.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	chunk.add_child(wire)
	var bracket: MeshInstance3D=block(chunk,end,Vector3(0.12,0.11,0.12),mat("metal",Color("#43463c"),0.75))
	bracket.name="TropicalServiceAnchor"
