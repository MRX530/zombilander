extends RefCounted
## Original modular roof geometry, in metres. The roof is visual-only and fits
## the declared footprint and roof envelope; the existing roof collider stays.
const Photo = preload("res://scripts/open_world/terrain/photographic_surfaces.gd")
const NAMES = ["clay_gable","metal_hip","offset_gable","cross_gable"]
static var meshes: Dictionary = {}
static var finishes: Dictionary = {}

static func style_for(id: String) -> int:
	return posmod(hash(id),NAMES.size())

static func triangle(st: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,normal_hint: Vector3) -> void:
	var normal: Vector3 = (c-a).cross(b-a)
	if normal.length_squared()<0.00000001: return
	if normal.dot(normal_hint)<0.0:
		var old: Vector3 = b
		b = c
		c = old
		normal = -normal
	normal = normal.normalized()
	for p in [a,b,c]:
		st.set_normal(normal)
		st.set_uv(Vector2(p.x,p.z))
		st.add_vertex(p)

static func quad(st: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,d: Vector3,hint: Vector3) -> void:
	triangle(st,a,b,c,hint)
	triangle(st,a,c,d,hint)

## Intersection of a parallel sheet rib with the clipped upper edge of a
## triangular or trapezoidal slope. Real corrugations stay parallel at hips.
static func top_at(a: Vector3,b: Vector3,c: Vector3,d: Vector3,u: float) -> Vector3:
	var axis: Vector3 = b-a
	var left: float = clampf((d-a).dot(axis)/axis.length_squared(),0.0,1.0)
	var right: float = clampf((c-a).dot(axis)/axis.length_squared(),0.0,1.0)
	if u<left: return a.lerp(d,u/maxf(left,0.00001))
	if u>right: return b.lerp(c,(1.0-u)/maxf(1.0-right,0.00001))
	return d.lerp(c,(u-left)/maxf(right-left,0.00001))

## Folded sheet metal: real raised ribs run up the slope, clipped at the hips.
static func panel(st: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,d: Vector3) -> void:
	var count: int = maxi(1,ceili(a.distance_to(b)/0.31))
	for i in range(count):
		var cuts: Array[float] = [0.0,0.13,0.23,0.37,0.47,1.0]
		var rise: Array[float] = [0.0,0.0,0.035,0.035,0.0,0.0]
		for j in range(cuts.size()-1):
			var u: float = (float(i)+cuts[j])/count
			var v: float = (float(i)+cuts[j+1])/count
			var p: Vector3 = a.lerp(b,u)+Vector3.UP*rise[j]
			var q: Vector3 = a.lerp(b,v)+Vector3.UP*rise[j+1]
			var r: Vector3 = top_at(a,b,c,d,v)+Vector3.UP*rise[j+1]
			var s: Vector3 = top_at(a,b,c,d,u)+Vector3.UP*rise[j]
			quad(st,p,q,r,s,Vector3.UP)

## Ribbed triangular cross slope. Each sheet strip is clipped to the valley,
## with an aligned rise along the ridge and diagonal flashing.
static func cross_panel(st: SurfaceTool,origin: Vector3,ridge: Vector3,valley: Vector3) -> void:
	var count: int = maxi(1,ceili(origin.distance_to(ridge)/0.31))
	var cuts: Array[float] = [0.0,0.13,0.23,0.37,0.47,1.0]
	var rise: Array[float] = [0.0,0.0,0.035,0.035,0.0,0.0]
	for i in range(count):
		for j in range(cuts.size()-1):
			var u: float = (float(i)+cuts[j])/count
			var v: float = (float(i)+cuts[j+1])/count
			var p: Vector3 = origin.lerp(ridge,u)+Vector3.UP*rise[j]*minf(1.0,u*count)
			var q: Vector3 = origin.lerp(ridge,v)+Vector3.UP*rise[j+1]*minf(1.0,v*count)
			var r: Vector3 = origin.lerp(valley,v)+Vector3.UP*rise[j+1]*minf(1.0,v*count)
			var s: Vector3 = origin.lerp(valley,u)+Vector3.UP*rise[j]*minf(1.0,u*count)
			quad(st,p,q,r,s,Vector3.UP)

## Folded flashing closes the meeting line of two differently cut sheets.
## Taper endpoints so no geometry spills outside the declared parcel.
static func seam(st: SurfaceTool,a: Vector3,b: Vector3) -> void:
	var direction := Vector3(b.x-a.x,0,b.z-a.z).normalized()
	var side := Vector3(-direction.z,0,direction.x)*0.075
	var mid: Vector3 = a.lerp(b,0.5)
	var tip_a: Vector3 = a+Vector3.UP*0.035
	var tip_b: Vector3 = b+Vector3.UP*0.035
	var crest: Vector3 = mid+Vector3.UP*0.035
	for sign_value in [-1.0,1.0]:
		var edge: Vector3 = mid+side*sign_value+Vector3.UP*0.012
		triangle(st,tip_a,crest,edge,Vector3.UP)
		triangle(st,crest,tip_b,edge,Vector3.UP)

static func material_for(style: int) -> Material:
	if finishes.has(style): return finishes[style]
	var color: Color = [Color("#a59782"),Color("#9eaaa4"),Color("#ae826a"),Color("#8f9fa9")][style]
	var map: Texture2D = Photo.architecture_texture("metal","albedo")
	var mat: Material
	if map!=null:
		var weathered := ShaderMaterial.new()
		weathered.shader = preload("res://shaders/residential_metal.gdshader")
		weathered.set_shader_parameter("paint",color)
		weathered.set_shader_parameter("weathering",map)
		mat = weathered
	else:
		var fallback := StandardMaterial3D.new()
		fallback.albedo_color = color
		fallback.roughness = 0.93
		mat = fallback
	finishes[style] = mat
	return mat

static func roof(size: Vector3,style: int, cross_gable: bool = true) -> MeshInstance3D:
	if style<=0 or style>=NAMES.size(): return null
	var key: Array = [size,style,cross_gable]
	if not meshes.has(key):
		var x: float = size.x*0.5
		var z: float = size.z*0.5
		var h: float = size.y-0.035
		var a := Vector3(-x,0,-z)
		var b := Vector3(x,0,-z)
		var c := Vector3(x,0,z)
		var d := Vector3(-x,0,z)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_material(material_for(style))
		var attic := SurfaceTool.new()
		attic.begin(Mesh.PRIMITIVE_TRIANGLES)
		attic.set_material(Photo.architecture("plaster_worn",Color("#aaa18e"),1.8))
		if style==1:
			var r0 := Vector3(0,h,-z*0.43)
			var r1 := Vector3(0,h,z*0.43)
			panel(st,a,b,r0,r0)
			panel(st,b,c,r1,r0)
			panel(st,c,d,r1,r1)
			panel(st,d,a,r0,r1)
			seam(st,r0,r1)
			for pair in [[a,r0],[b,r0],[c,r1],[d,r1]]: seam(st,pair[0],pair[1])
		elif style==2:
			var r0 := Vector3(-x*0.34,h,-z)
			var r1 := Vector3(-x*0.34,h,z)
			panel(st,b,c,r1,r0)
			panel(st,d,a,r0,r1)
			triangle(attic,a,b,r0,Vector3.FORWARD)
			triangle(attic,c,d,r1,Vector3.BACK)
			seam(st,r0,r1)
		else:
			var r0 := Vector3(-x,h,0)
			var r1 := Vector3(x,h,0)
			panel(st,a,b,r1,r0)
			triangle(attic,d,a,r0,Vector3.LEFT)
			triangle(attic,b,c,r1,Vector3.RIGHT)
			if cross_gable:
				# Intersect a front-facing gable with the main roof. Shared valley
				# vertices prevent overlapping faces and leave a real T silhouette.
				var cw: float = x*0.46
				var center := Vector3(0,h,0)
				var ridge := Vector3(0,h,z)
				var l := Vector3(-cw,0,z)
				var r := Vector3(cw,0,z)
				panel(st,d,l,center,r0)
				panel(st,r,c,r1,center)
				# The clipped cross slopes meet the continuous valley flashing.
				cross_panel(st,center,ridge,l)
				cross_panel(st,center,ridge,r)
				triangle(attic,l,r,ridge,Vector3.BACK)
				seam(st,l,center)
				seam(st,r,center)
				seam(st,center,ridge)
			else:
				panel(st,c,d,r0,r1)
			seam(st,r0,r1)
		# Close the eave underside with a single material surface.
		quad(st,a,d,c,b,Vector3.DOWN)
		var mesh: ArrayMesh = st.commit()
		if style!=1: attic.commit(mesh)
		meshes[key] = mesh
	var node := MeshInstance3D.new()
	node.mesh = meshes[key]
	node.set_meta("roof_style",NAMES[style])
	return node
