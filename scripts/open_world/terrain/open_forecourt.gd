extends RefCounted
## Rasterize only the actual imported surfaces at pedestrian height. No
## bounding box over the canopy, no physics changes to the closed shells.
const STEP:float=0.32
const LOW:float=0.35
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
		var faces:PackedVector3Array=mesh.mesh.get_faces()
		for i in range(0,faces.size(),3):
			var triangle:Array[Vector3]=[transform*faces[i],transform*faces[i+1],transform*faces[i+2]]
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
	# Track overhead mesh nodes separately, without disabling their physics.
	var roofs:Array[MeshInstance3D]=[]
	for child in anchor.find_children("*","MeshInstance3D",true,false):
		var mesh:MeshInstance3D=child
		if mesh.mesh==null:continue
		var box:AABB=parent.global_transform.affine_inverse()*mesh.global_transform*mesh.get_aabb()
		if box.position.y>HIGH and box.size.x>1.0 and box.size.z>1.0:roofs.append(mesh)
	parent.set_meta("forecourt_roofs",roofs)
	return true
