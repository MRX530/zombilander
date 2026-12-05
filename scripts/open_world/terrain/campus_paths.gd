extends RefCounted
const Grid=preload("res://scripts/open_world/core/chunk_coordinates.gd")
const Grade=preload("res://scripts/open_world/terrain/foundation_grade.gd")
static var material:StandardMaterial3D
static func add(chunk:Node3D,descriptor:Dictionary,field)->void:
	if material==null:
		material=StandardMaterial3D.new()
		material.albedo_color=Color("#77766a")
		material.roughness=1.0
		material.cull_mode=BaseMaterial3D.CULL_DISABLED
	var origin:Vector2=Vector2(descriptor.cell)*Grid.CHUNK_SIZE
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for path in descriptor.campus_paths:
		var nx:int=ceili(path.size.x/0.5)
		var nz:int=ceili(path.size.y/0.5)
		for x in range(nx):
			for z in range(nz):
				var a:Vector2=path.position+path.size*Vector2(float(x)/nx,float(z)/nz)
				var b:Vector2=path.position+path.size*Vector2(float(x+1)/nx,float(z+1)/nz)
				for p in [a,Vector2(b.x,a.y),b,a,b,Vector2(a.x,b.y)]:
					st.set_normal(Vector3.UP)
					st.add_vertex(Vector3(p.x-origin.x,Grade.chunk_height(chunk,field,p)+0.035,p.y-origin.y))
	var mesh:=MeshInstance3D.new()
	mesh.name="CampusWalkway"
	mesh.mesh=st.commit()
	mesh.material_override=material
	mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.set_meta("campus_id",descriptor.campus_id)
	chunk.add_child(mesh)
