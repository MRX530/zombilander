extends RefCounted
## Rasterize only the actual imported surfaces at pedestrian height. No
## bounding box over the canopy, no physics changes to the closed shells.
const STEP:float=0.32
const LOW:float=0.55
const HIGH:float=2.10
static var layouts:Dictionary={}
static func clip_y(points:Array[Vector3],y:float,above:bool)->Array[Vector3]:
	var out:Array[Vector3]=[]
	if points.is_empty():return out
	var prev:Vector3=points.back()
	var pin:bool=prev.y>=y if above else prev.y<=y
	for cur in points:
		var cin:bool=cur.y>=y if above else cur.y<=y
		if cin!=pin:
			out.append(prev.lerp(cur,(y-prev.y)/(cur.y-prev.y)))
		if cin:out.append(cur)
		prev=cur
		pin=cin
	return out

static func stamp(poly:Array[Vector3],cells:Dictionary)->void:
	if poly.size()<3:return
	var flat:=PackedVector2Array()
	var lo:=Vector2.INF
	var hi:Vector2=-Vector2.INF
	for v in poly:
		var p:=Vector2(v.x,v.z)
		flat.append(p)
		lo=lo.min(p)
		hi=hi.max(p)
	var a:=Vector2i((lo/STEP).floor())
	var b:=Vector2i((hi/STEP).floor())
	for x in range(a.x,b.x+1):
		for z in range(a.y,b.y+1):
			var key:=Vector2i(x,z)
			if cells.has(key):continue
			var center:Vector2=(Vector2(key)+Vector2.ONE*0.5)*STEP
			var hit:bool=Geometry2D.is_point_in_polygon(center,flat)
			if not hit:
				for i in range(flat.size()):
					var near:Vector2=Geometry2D.get_closest_point_to_segment(center,flat[i],flat[(i+1)%flat.size()])
					if center.distance_to(near)<=STEP*0.72:hit=true;break
			if hit:cells[key]=true

static func compute(parent:Node3D,anchor:Node3D)->Dictionary:
	var cells:Dictionary={}
	var overhead:Array[MeshInstance3D]=[]
	for child in anchor.find_children("*","MeshInstance3D",true,false):
		var mesh:MeshInstance3D=child
		if mesh.mesh==null:continue
		var transform:Transform3D=parent.global_transform.affine_inverse()*mesh.global_transform
		var bounds:AABB=transform*mesh.get_aabb()
		if bounds.position.y>HIGH:
			overhead.append(mesh)
			continue
		for surface in range(mesh.mesh.get_surface_count()):
			var material:Material=mesh.mesh.surface_get_material(surface)
			if material!=null and material.resource_name.to_lower().begins_with("weed"):continue
			var arrays:Array=mesh.mesh.surface_get_arrays(surface)
			var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
			var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
			var count:int=indices.size() if not indices.is_empty() else vertices.size()
			for i in range(0,count,3):
				var a:int=indices[i] if not indices.is_empty() else i
				var b:int=indices[i+1] if not indices.is_empty() else i+1
				var d:int=indices[i+2] if not indices.is_empty() else i+2
				var triangle:Array[Vector3]=[transform*vertices[a],transform*vertices[b],transform*vertices[d]]
				var poly:Array[Vector3]=clip_y(clip_y(triangle,LOW,true),HIGH,false)
				stamp(poly,cells)
	# Coalesce contiguous rows into rectangular blockers, bounded per asset.
	var rects:Array[Rect2]=[]
	while not cells.is_empty():
		var key:Vector2i=cells.keys()[0]
		var width:int=1
		while cells.has(key+Vector2i(width,0)):width+=1
		var depth:int=1
		while true:
			var full:bool=true
			for x in range(width):
				if not cells.has(key+Vector2i(x,depth)):full=false;break
			if not full:break
			depth+=1
		for x in range(width):
			for z in range(depth):cells.erase(key+Vector2i(x,z))
		rects.append(Rect2(Vector2(key)*STEP,Vector2(width,depth)*STEP))
	return {"rects":rects,"overhead":overhead}

static func attach(parent:Node3D,descriptor:Dictionary,add_solid:Callable)->bool:
	var anchor:Node3D=parent.get_node_or_null("ExternalHouse")
	if anchor==null:return false
	var key:String="%s:%s" % [descriptor.external_scale,str(descriptor.facing)]
	var rects:Array[Rect2]=[]
	if layouts.has(key):
		rects.assign(layouts[key])
	else:
		var layout:Dictionary=compute(parent,anchor)
		rects.assign(layout.rects)
		if rects.is_empty() or rects.size()>180:return false
		layouts[key]=rects
	var nav:Array[Rect2]=[]
	for rect in rects:
		var p:Vector2=rect.get_center()
		add_solid.call(parent,Vector3(p.x,(HIGH-0.35)*0.5,p.y),Vector3(rect.size.x,HIGH+0.35,rect.size.y),"FuelObstacle")
		nav.append(Rect2(descriptor.position+rect.position,rect.size))
	parent.set_meta("walkable_forecourt",true)
	parent.set_meta("forecourt_obstacles",nav)
	# Source GLB is one mesh with 20 material surfaces. Separate high
	# triangles (including the canopy mixed with steel columns) by index.
	# UVs, normals, materials and all original triangle indices are retained.
	var roofs:Array[MeshInstance3D]=split_overhead(parent,anchor)
	parent.set_meta("forecourt_roofs",roofs)
	return true

static func split_overhead(parent:Node3D,anchor:Node3D)->Array[MeshInstance3D]:
	var roofs:Array[MeshInstance3D]=[]
	for child in anchor.find_children("*","MeshInstance3D",true,false):
		var node:MeshInstance3D=child
		var original:Mesh=node.mesh
		if original==null:continue
		var transform:Transform3D=parent.global_transform.affine_inverse()*node.global_transform
		var lower:=ArrayMesh.new()
		var upper:=ArrayMesh.new()
		var roof_bounds:=AABB()
		var roof_count:int=0
		for surface in range(original.get_surface_count()):
			var arrays:Array=original.surface_get_arrays(surface)
			var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
			var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
			if indices.is_empty():
				for i in range(vertices.size()):indices.append(i)
			var high_indices:=PackedInt32Array()
			var low_indices:=PackedInt32Array()
			for i in range(0,indices.size(),3):
				var a:int=indices[i]
				var b:int=indices[i+1]
				var d:int=indices[i+2]
				var high:bool=(transform*vertices[a]).y>HIGH and (transform*vertices[b]).y>HIGH and (transform*vertices[d]).y>HIGH
				if high:
					for index in [a,b,d]:
						high_indices.append(index)
						var v:Vector3=vertices[index]
						roof_bounds=AABB(v,Vector3.ZERO) if roof_count==0 else roof_bounds.expand(v)
						roof_count+=1
				else:low_indices.append_array(PackedInt32Array([a,b,d]))
			var mat:Material=original.surface_get_material(surface)
			if not low_indices.is_empty():
				var low_arrays:Array=arrays.duplicate()
				low_arrays[Mesh.ARRAY_INDEX]=low_indices
				lower.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,low_arrays)
				lower.surface_set_material(lower.get_surface_count()-1,mat)
			if not high_indices.is_empty():
				var high_arrays:Array=arrays.duplicate()
				high_arrays[Mesh.ARRAY_INDEX]=high_indices
				upper.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,high_arrays)
				upper.surface_set_material(upper.get_surface_count()-1,mat)
		if upper.get_surface_count()==0:continue
		var roof:=MeshInstance3D.new()
		roof.name="ForecourtOverhead"
		roof.mesh=upper
		roof.set_meta("forecourt_roof_bounds",roof_bounds)
		roof.custom_aabb=roof_bounds
		roof.cast_shadow=node.cast_shadow
		node.add_child(roof)
		node.mesh=lower if lower.get_surface_count()>0 else null
		roofs.append(roof)
	return roofs
