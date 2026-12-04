extends RefCounted
## C06-A: isolated architectural candidate. No new gameplay or save contract.
## The existing third lot and ground collision remain authoritative.
const Photo = preload("res://scripts/open_world/terrain/photographic_surfaces.gd")
const TARGET_CELL := Vector2i(-2,0)
const RISE: float = 3.10
const WALL_TOP: float = 5.92
static var enabled: bool = false
static var materials: Dictionary = {}

static func pick_site(cell: Vector2i,data: Dictionary) -> String:
	if cell!=TARGET_CELL: return ""
	var ids: Array[String] = []
	for lot in data.buildings:
		if lot.kind=="house" and lot.get("scale_v3",false): ids.append(lot.id)
	ids.sort()
	return ids[0] if not ids.is_empty() else ""

static func mat(key: String,tint: Color,scale: float) -> Material:
	var id: Array = [key,tint,scale]
	if not materials.has(id):
		var m: Material = Photo.architecture(key,tint,scale)
		if m==null:
			var fallback := StandardMaterial3D.new()
			fallback.albedo_color=tint
			fallback.roughness=.94
			m=fallback
		materials[id]=m
	return materials[id]

static func block(p: Node3D,n: String,at: Vector3,size: Vector3,m: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name=n
	var mesh := BoxMesh.new()
	mesh.size=size
	node.mesh=mesh
	node.material_override=m
	node.position=at
	p.add_child(node,true)
	return node

# Four real wall segments surround each recessed opening.
static func panel(p: Node3D,n: String,center: float,span: float,base: float,height: float,z: float,opening: Vector2,sill: float,wall: Material,trim: Material,glass: Material,iron: Material,wood: Material,boarded: bool=false) -> void:
	var wing: float=(span-opening.x)*.5
	var top: float=height-sill-opening.y
	var y: float=base+sill+opening.y*.5
	for side in [-1.0,1.0]:
		block(p,n+"Jamb",Vector3(center+side*(opening.x+wing)*.5,base+height*.5,z),Vector3(wing,height,.24),wall)
		block(p,n+"Frame",Vector3(center+side*(opening.x*.5+.045),y,z+.09),Vector3(.09,opening.y+.16,.15),trim)
	if sill>.001: block(p,n+"Below",Vector3(center,base+sill*.5,z),Vector3(opening.x,sill,.24),wall)
	if top>.001: block(p,n+"Lintel",Vector3(center,base+sill+opening.y+top*.5,z),Vector3(opening.x,top,.24),wall)
	block(p,n+"Head",Vector3(center,y+opening.y*.5+.045,z+.09),Vector3(opening.x+.18,.09,.15),trim)
	block(p,n+"Sill",Vector3(center,base+sill-.035,z+.11),Vector3(opening.x+.22,.07,.28),trim)
	block(p,n+"Recess",Vector3(center,y,z-.085),Vector3(opening.x,opening.y,.025),glass)
	if sill>.1:
		for i in range(5):
			block(p,n+"Grille",Vector3(center+opening.x*(float(i)/4.0-.5),y,z+.13),Vector3(.025,opening.y,.035),iron)
		for offset in [-.27,.27]:
			block(p,n+"Crossbar",Vector3(center,y+opening.y*offset,z+.135),Vector3(opening.x,.028,.035),iron)
		if boarded:
			for i in range(3):
				var board:=block(p,n+"Board",Vector3(center,y+(i-1)*opening.y*.31,z+.16),Vector3(opening.x+.14,.17,.055),wood)
				board.rotation.z=.06 if i%2==0 else -.09

static func mount(home: Node3D) -> void:
	if home.has_node("CasaDosPlantas"): return
	var size: Vector3=home.dimensions
	var w: float=size.x*.5
	var d: float=size.z*.5
	for child in home.get_children():
		if not child is Node3D or child is CollisionObject3D: continue
		if child is MeshInstance3D and child.position.y<0.0: continue
		child.hide()
	home.set_meta("two_storey_preview",true)
	var p := Node3D.new()
	p.name="CasaDosPlantas"
	home.add_child(p)
	var sand:=mat("plaster_worn",Color("#b4a58b"),2.1)
	var ochre:=mat("plaster_worn",Color("#a78f73"),2.1)
	var concrete:=mat("plaster_worn",Color("#9e9988"),1.5)
	var base:=mat("brick",Color("#817363"),1.2)
	var iron:=mat("metal",Color("#54544b"),.8)
	var wood:=mat("wood_planks",Color("#78664e"),1.1)
	var glass:=mat("metal",Color("#343d3d"),.6)
	var water:=mat("metal",Color("#454b48"),1.2)
	for floor_id in range(2):
		var y: float=floor_id*RISE
		var h: float=RISE if floor_id==0 else WALL_TOP-RISE
		var wall: Material=sand if floor_id==0 else ochre
		var center_span: float=1.48
		var side_span: float=(size.x-center_span)*.5
		var front:=Node3D.new()
		front.name="GroundFacade" if floor_id==0 else "UpperFacade"
		p.add_child(front)
		panel(front,"Central",0,center_span,y,h,d-.12,Vector2(.9,2.1) if floor_id==0 else Vector2(.88,1.04),0.0 if floor_id==0 else .94,wall,concrete,wood if floor_id==0 else glass,iron,wood)
		for side in [-1.0,1.0]:
			panel(front,"Window",side*(center_span+side_span)*.5,side_span,y,h,d-.12,Vector2(minf(1.30,side_span-.35),1.05),.95,wall,concrete,glass,iron,wood,floor_id==0 and side<0)
			var side_wall:=Node3D.new()
			side_wall.name="SideElevation"
			side_wall.rotation.y=side*PI*.5
			p.add_child(side_wall,true)
			panel(side_wall,"SideWindow",0,size.z,y,h,w-.12,Vector2(1.30,1.05),.95,wall,concrete,glass,iron,wood)
		var rear:=Node3D.new()
		rear.name="RearElevation"
		rear.rotation.y=PI
		p.add_child(rear,true)
		panel(rear,"RearWindow",0,size.x,y,h,d-.12,Vector2(1.45,1.05),.95,wall,concrete,glass,iron,wood)
	# Wrap exposed floor edge and plinth continuously around the facade.
	for side in [-1.0,1.0]:
		for band in [[.22,.44,base],[RISE-.11,.22,concrete],[WALL_TOP+.02,.20,concrete]]:
			block(p,"FacadeBand",Vector3(0,float(band[0]),side*d),Vector3(size.x+.12,float(band[1]),.14),band[2])
			block(p,"SideBand",Vector3(side*w,float(band[0]),0),Vector3(.14,float(band[1]),size.z+.12),band[2])
	# Flat concrete roof, parapet cap and one recessed drainage gap.
	block(p,"RoofSlab",Vector3(0,WALL_TOP+.11,0),Vector3(size.x+.18,.22,size.z+.18),concrete)
	for side in [-1.0,1.0]:
		block(p,"SideParapet",Vector3(side*(w-.07),WALL_TOP+.49,0),Vector3(.18,.54,size.z),ochre)
		block(p,"SideCoping",Vector3(side*(w-.07),WALL_TOP+.79,0),Vector3(.27,.08,size.z+.14),concrete)
		for x in [-1.0,1.0]:
			var span: float=(size.x-.30)*.5
			block(p,"ParapetSegment",Vector3(x*(span+.30)*.5,WALL_TOP+.49,side*(d-.07)),Vector3(span,.54,.18),ochre)
			block(p,"Coping",Vector3(x*(span+.30)*.5,WALL_TOP+.79,side*(d-.07)),Vector3(span+.08,.08,.27),concrete)
	# Recessed porch shade and roof equipment remain inside the existing lot.
	block(p,"EntryCanopy",Vector3(0,2.52,d+.29),Vector3(2.38,.16,.67),concrete)
	for side in [-1.0,1.0]:
		block(p,"CanopyBracket",Vector3(side*.95,2.37,d+.12),Vector3(.11,.22,.44),iron)
	var tank:=MeshInstance3D.new()
	tank.name="Tinaco"
	var cylinder:=CylinderMesh.new()
	cylinder.top_radius=.46
	cylinder.bottom_radius=.49
	cylinder.height=.93
	cylinder.radial_segments=24
	tank.mesh=cylinder
	tank.material_override=water
	tank.position=Vector3(-w+.86,WALL_TOP+.76,-d+.96)
	p.add_child(tank)
	block(p,"TankFooting",Vector3(tank.position.x,WALL_TOP+.29,tank.position.z),Vector3(1.13,.15,1.13),concrete)
	var pipe:=block(p,"DrainPipe",Vector3(w-.26,WALL_TOP*.5,d+.055),Vector3(.075,WALL_TOP,.075),iron)
	pipe.set_meta("drainage",true)
	p.set_meta("floor_rise",RISE)
	p.set_meta("visual_preview_only",true)
