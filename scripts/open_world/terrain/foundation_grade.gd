extends RefCounted
## C6: local earth grading only; source elevations, buildings and IDs are
## immutable. Refine the original 2 m terrain only where imported plinths
## need cover. The same triangles feed visual and physical terrain.
const SPACING:float=2.0
const SUB:int=4
const STEP:float=0.5
const REVEAL:float=0.04
const Foot=preload("res://scripts/open_world/terrain/foundation_footprint.gd")
const REACH:float=3.6
const SLOPE:float=0.42
const MAX_LIFT:float=1.5

static func rect_for(lot:Dictionary)->Rect2:
	return Foot.world_rect(lot)

static func distance_to(rect:Rect2,p:Vector2)->float:
	return (p-p.clamp(rect.position,rect.end)).length()

static func base_height(field,p:Vector2)->float:
	var start:Vector2=(p/SPACING).floor()*SPACING
	var uv:Vector2=(p-start)/SPACING
	var a:float=field.height_at(start.x,start.y)
	var b:float=field.height_at(start.x+SPACING,start.y)
	var d:float=field.height_at(start.x,start.y+SPACING)
	var e:float=field.height_at(start.x+SPACING,start.y+SPACING)
	return a+(b-a)*uv.x+(d-a)*uv.y if uv.x+uv.y<=1.0 else e+(d-e)*(1.0-uv.x)+(b-e)*(1.0-uv.y)

static func grading_rect(lot:Dictionary)->Rect2:
	if lot.get("forecourt_grade",false):
		return Rect2(lot.position-lot.footprint*0.5,lot.footprint)
	return rect_for(lot)

static func candidates(buildings:Array)->Array[Dictionary]:
	var result:Array[Dictionary]=[]
	for lot in buildings:
		# Shared fuel apron uses a canonical world-space fill surface.
		if lot.has("external_asset") and (lot.external_asset!="vinish_fuel" or lot.get("forecourt_grade",false)):
			result.append(lot)
	return result

static func height_for(p:Vector2,base:float,origin:Vector2,targets:Array[Dictionary],buildings:Array,roads)->float:
	var local:Vector2=p-origin
	var edge:float=minf(minf(local.x,local.y),minf(32.0-local.x,32.0-local.y))
	var safe:float=maxf(0.0,minf(edge-0.25,roads.distance_at(p.x,p.y)-5.0))*SLOPE
	var lift:float=0.0
	for lot in targets:
		var rect:Rect2=grading_rect(lot)
		var distance:float=distance_to(rect,p)
		if distance>=REACH:continue
		if lot.get("forecourt_grade",false):
			# Both sides of a reserved internal seam evaluate the same
			# world-space function. The entire apron is reserved, so no
			# local-neighbor or chunk-edge attenuation is necessary.
			var apron_limit:float=minf(maxf(0.0,roads.distance_at(p.x,p.y)-5.0)*SLOPE,(REACH-distance)*SLOPE)
			var apron_rise:float=clampf(float(lot.floor_y)-0.015-base,0.0,MAX_LIFT)
			lift=maxf(lift,minf(apron_rise,apron_limit))
			continue
		if safe<=0.0:continue
		var limit:float=minf(safe,(REACH-distance)*SLOPE)
		for other in buildings:
			if other.id==lot.id:continue
			# No grading beneath another building or its authored courtyard.
			limit=minf(limit,maxf(0.0,distance_to(Rect2(other.position-other.footprint*0.5,other.footprint),p)-0.25)*SLOPE)
			if other.has("court_rect"):
				limit=minf(limit,maxf(0.0,distance_to(other.court_rect,p)-0.15)*SLOPE)
		var rise:float=clampf(Foot.contact_y(lot)-REVEAL-base,0.0,MAX_LIFT)
		lift=maxf(lift,minf(rise,limit))
	return base+lift

static func blend3(a:Variant,b:Variant,c:Variant,d:Variant,u:float,v:float)->Variant:
	if u+v<=1.0:return a+(b-a)*u+(c-a)*v
	return d+(c-d)*(1.0-u)+(b-d)*(1.0-v)

static func refine(data:Dictionary,field,roads,buildings:Array)->Dictionary:
	var targets:Array[Dictionary]=candidates(buildings)
	if targets.is_empty():return data
	var arrays:Array=data.arrays
	var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var normals:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
	var tangents:PackedFloat32Array=arrays[Mesh.ARRAY_TANGENT]
	var colors:PackedColorArray=arrays[Mesh.ARRAY_COLOR]
	var uv:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV]
	var uv2:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV2]
	var indices:=PackedInt32Array()
	var tiles:Dictionary={}
	var origin:Vector2=data.origin
	var max_lift:float=0.0
	var raised:int=0
	for z in range(16):
		for x in range(16):
			var a:int=z*17+x
			var b:int=a+1
			var c:int=a+17
			var d:int=c+1
			var start:Vector2=origin+Vector2(x,z)*SPACING
			var tile:=Rect2(start,Vector2.ONE*SPACING)
			var nearby:bool=false
			for lot in targets:
				if grading_rect(lot).grow(REACH).intersects(tile,true):nearby=true;break
			if not nearby:
				indices.append_array(PackedInt32Array([a,b,c,b,d,c]))
				continue
			var heights:=PackedFloat32Array()
			var lifts:=PackedFloat32Array()
			var changed:bool=false
			for iz in range(SUB+1):
				for ix in range(SUB+1):
					var u:float=float(ix)/SUB
					var v:float=float(iz)/SUB
					var p:Vector2=start+Vector2(u,v)*SPACING
					var base:float=blend3(vertices[a].y,vertices[b].y,vertices[c].y,vertices[d].y,u,v)
					var y:float=height_for(p,base,origin,targets,buildings,roads)
					heights.append(y)
					lifts.append(y-base)
					if y-base>0.0001:changed=true
			if not changed:
				indices.append_array(PackedInt32Array([a,b,c,b,d,c]))
				continue
			tiles[Vector2i(x,z)]=heights
			var offset:int=vertices.size()
			for iz in range(SUB+1):
				for ix in range(SUB+1):
					var u:float=float(ix)/SUB
					var v:float=float(iz)/SUB
					var at:int=iz*(SUB+1)+ix
					var p:Vector2=start+Vector2(u,v)*SPACING
					var lift:float=lifts[at]
					var n:Vector3=blend3(normals[a],normals[b],normals[c],normals[d],u,v)
					if lift>0.0001:
						var px:Vector2=p+Vector2(STEP,0)
						var mx:Vector2=p-Vector2(STEP,0)
						var pz:Vector2=p+Vector2(0,STEP)
						var mz:Vector2=p-Vector2(0,STEP)
						var dyx:float=height_for(px,base_height(field,px),origin,targets,buildings,roads)-height_for(mx,base_height(field,mx),origin,targets,buildings,roads)
						var dyz:float=height_for(pz,base_height(field,pz),origin,targets,buildings,roads)-height_for(mz,base_height(field,mz),origin,targets,buildings,roads)
						n=Vector3(-dyx,2.0*STEP,-dyz)
						raised+=1
						max_lift=maxf(max_lift,lift)
					n=n.normalized()
					var tint:Color=blend3(colors[a],colors[b],colors[c],colors[d],u,v)
					# Earthier nearest the foundation, fading to the exact existing
					# terrain palette and grass coverage at the grading boundary.
					tint.a=lerpf(tint.a,minf(tint.a,0.25),smoothstep(0.0,0.45,lift)*0.72)
					vertices.append(Vector3(p.x-origin.x,heights[at],p.y-origin.y))
					normals.append(n)
					var tangent:Vector3=(Vector3.RIGHT-n*n.x).normalized()
					tangents.append_array(PackedFloat32Array([tangent.x,tangent.y,tangent.z,-1.0]))
					colors.append(tint)
					uv.append(blend3(uv[a],uv[b],uv[c],uv[d],u,v))
					uv2.append(blend3(uv2[a],uv2[b],uv2[c],uv2[d],u,v))
			for iz in range(SUB):
				for ix in range(SUB):
					var ia:int=offset+iz*(SUB+1)+ix
					var ib:int=ia+1
					var ic:int=ia+SUB+1
					var id:int=ic+1
					indices.append_array(PackedInt32Array([ia,ib,ic,ib,id,ic]))
	arrays[Mesh.ARRAY_VERTEX]=vertices
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_TANGENT]=tangents
	arrays[Mesh.ARRAY_COLOR]=colors
	arrays[Mesh.ARRAY_TEX_UV]=uv
	arrays[Mesh.ARRAY_TEX_UV2]=uv2
	arrays[Mesh.ARRAY_INDEX]=indices
	data.arrays=arrays
	data["grade_tiles"]=tiles
	data["grade_stats"]={"tiles":tiles.size(),"raised_vertices":raised,"max_lift":max_lift,"triangles":int(float(indices.size())/3.0)}
	return data

static func sample(tiles:Dictionary,origin:Vector2,p:Vector2)->float:
	var local:Vector2=p-origin
	var tile:=Vector2i((local/SPACING).floor())
	if not tiles.has(tile):return NAN
	var heights:PackedFloat32Array=tiles[tile]
	var fine:Vector2=(local-Vector2(tile)*SPACING)/STEP
	var ix:int=clampi(floori(fine.x),0,SUB-1)
	var iz:int=clampi(floori(fine.y),0,SUB-1)
	var a:int=iz*(SUB+1)+ix
	var u:float=clampf(fine.x-ix,0.0,1.0)
	var v:float=clampf(fine.y-iz,0.0,1.0)
	return blend3(heights[a],heights[a+1],heights[a+SUB+1],heights[a+SUB+2],u,v)

static func chunk_height(chunk:Node3D,field,p:Vector2)->float:
	var origin:Vector2=chunk.get_meta("grade_origin",Vector2.ZERO)
	var y:float=sample(chunk.get_meta("grade_tiles",{}),origin,p)
	return y if is_finite(y) else base_height(field,p)

static func adjust_record(chunk:Node3D,field,record:Dictionary)->Dictionary:
	if not record.has("ground") or not record.has("position"):return record
	var p:Vector2=record.position
	var base:float=base_height(field,p)
	var y:float=chunk_height(chunk,field,p)
	if y<=base+0.001:return record
	var result:Dictionary=record.duplicate()
	result["ground"]=float(record.ground)+y-base
	return result
