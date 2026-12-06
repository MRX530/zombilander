extends RefCounted
## Direct mesh correction of broad ground-floor concrete slab components.
## Never alter walls, roof, door, upper floor, separate props, or the
## gas station's functional pavement. Original pinned GLB is unchanged.
const Foot=preload("res://scripts/open_world/terrain/foundation_footprint.gd")
# Measured connected component bounding boxes (source XZ and top Y).
# All are broad, low concrete pieces; separate small steps/debris are kept.
const SLABS={
	"vinish_boarded_house":[9.10,7.65,0.45],
	"vinish_diner":[12.40,5.40,0.40],
	"vinish_school":[20.20,10.80,0.50],
	"vinish_motel":[20.20,9.50,0.25],
	"vinish_bungalow":[15.08,11.54,0.30],
	"vinish_modern":[12.80,2.74,0.15],
}
static var cache:Dictionary={}
static var reports:Dictionary={}

static func root_of(parents:PackedInt32Array,i:int)->int:
	while parents[i]!=i:i=parents[i]
	return i

static func trim_arrays(arrays:Array,id:String)->Dictionary:
	var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
	if indices.is_empty():
		for i in range(vertices.size()):indices.append(i)
	var count:int=int(float(indices.size())/3.0)
	var parents:=PackedInt32Array()
	parents.resize(count)
	for i in range(count):parents[i]=i
	var seen:Dictionary={}
	for i in range(count):
		for k in range(3):
			var v:Vector3=vertices[indices[i*3+k]]
			var key:=Vector3i((v*10000.0).round())
			if seen.has(key):
				var a:int=root_of(parents,i)
				var b:int=root_of(parents,int(seen[key]))
				if a!=b:parents[a]=b
			else:seen[key]=i
	var groups:Dictionary={}
	for i in range(count):
		var r:int=root_of(parents,i)
		if not groups.has(r):groups[r]=[]
		groups[r].append(i)
	var selected:Dictionary={}
	var target:Array=SLABS[id]
	var wall:Rect2=Foot.source_rect(id)
	var before:float=0.0
	for key in groups:
		var lo:=Vector3.INF
		var hi:Vector3=-Vector3.INF
		for triangle in groups[key]:
			for k in range(3):
				var v:Vector3=vertices[indices[int(triangle)*3+k]]
				lo=lo.min(v)
				hi=hi.max(v)
		if absf((hi.x-lo.x)-float(target[0]))>0.12 or absf((hi.z-lo.z)-float(target[1]))>0.12 or absf(hi.y-float(target[2]))>0.06 or lo.y< -0.06:continue
		for triangle in groups[key]:
			selected[triangle]=true
			for k in range(3):
				var v:Vector3=vertices[indices[int(triangle)*3+k]]
				var p:=Vector2(v.x,v.z)
				before=maxf(before,p.distance_to(p.clamp(wall.position,wall.end)))
	if selected.is_empty():return {}
	var output:PackedVector3Array=vertices.duplicate()
	var touched:Dictionary={}
	var after:float=0.0
	for triangle in selected:
		for k in range(3):
			var index:int=indices[int(triangle)*3+k]
			if touched.has(index):continue
			touched[index]=true
			var v:Vector3=output[index]
			var p:=Vector2(v.x,v.z).clamp(wall.position,wall.end)
			output[index]=Vector3(p.x,v.y,p.y)
			after=maxf(after,p.distance_to(p.clamp(wall.position,wall.end)))
	var result:=PackedInt32Array()
	var removed:int=0
	for i in range(count):
		var a:int=indices[i*3]
		var b:int=indices[i*3+1]
		var d:int=indices[i*3+2]
		if selected.has(i) and (output[b]-output[a]).cross(output[d]-output[a]).length_squared()<0.000000001:
			removed+=1
			continue
		result.append_array(PackedInt32Array([a,b,d]))
	var rebuilt:Array=arrays.duplicate()
	rebuilt[Mesh.ARRAY_VERTEX]=output
	rebuilt[Mesh.ARRAY_INDEX]=result
	return {"arrays":rebuilt,"before":before,"after":after,"triangles_removed":removed,"selected":selected.size()}

static func apply(model:Node3D,id:String)->Dictionary:
	if not SLABS.has(id):return {"selected":0,"before":0.0,"after":0.0}
	for child in model.find_children("*","MeshInstance3D",true,false):
		var node:MeshInstance3D=child
		var original:Mesh=node.mesh
		if original==null:continue
		var key:Array=[id,original]
		if cache.has(key):
			node.mesh=cache[key]
			return reports[key]
		var result:=ArrayMesh.new()
		var report:Dictionary={}
		for i in range(original.get_surface_count()):
			var mat:Material=original.surface_get_material(i)
			var arrays:Array=original.surface_get_arrays(i)
			if mat!=null and mat.resource_name.to_lower()=="concrete":
				var corrected:Dictionary=trim_arrays(arrays,id)
				if not corrected.is_empty():
					arrays=corrected.arrays
					report={"selected":corrected.selected,"before":corrected.before,"after":corrected.after,"triangles_removed":corrected.triangles_removed}
			result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
			result.surface_set_material(result.get_surface_count()-1,mat)
		if report.is_empty():continue
		cache[key]=result
		reports[key]=report
		node.mesh=result
		return report
	return {}
