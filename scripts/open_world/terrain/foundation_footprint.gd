extends RefCounted
## C6 R2: measured wall footprints in the unmodified GLB coordinates.
## The full model AABB includes props, roof overhangs, signs and porches.
## Keep its existing centering, orientation and scale; use the wall outline
## only for foundation visuals and local grading. Nothing here changes IDs.
## [wall min X,Z,max X,Z, original AABB center X,Z, min Y, wall base Y]
const WALLS={
	"vinish_boarded_house":[-4.5,-3.5,4.5,3.5,-0.180765,0.61170,-0.15284,0.45],
	"vinish_diner":[-6.0,-2.5,6.0,2.5,-1.1,1.412405,-0.18855,0.40],
	"vinish_storefront":[-4.0,-5.0,4.0,5.0,0.0,1.46225,-0.09722,0.0],
	"vinish_warehouse":[-8.0,-6.0,8.0,6.0,0.135095,2.20719,-0.14089,0.0],
	"vinish_fuel":[-6.5,-5.0,-1.5,-1.0,-0.8,0.0,-0.17708,0.12],
	"vinish_school":[-10.0,-5.0,10.0,5.0,0.344775,1.997555,-0.19774,0.5],
	"vinish_hospital":[-13.0,-6.0,13.0,6.0,0.0,1.95075,-0.16017,0.0],
	"vinish_motel":[-10.0,-3.5,10.0,3.5,0.602065,2.4,-0.12099,0.25],
	"vinish_factory":[-9.0,-6.0,9.0,6.0,1.08401,1.389225,-0.17369,0.0],
	"vinish_apartments":[-7.0,-5.0,7.0,5.0,-0.028845,1.293855,-0.16286,0.0],
	"vinish_shack":[-2.0,-1.7,2.0,1.7,0.771875,0.82942,0.0,0.0],
	"vinish_modern":[-6.0,-4.0,6.0,4.0,-0.10,1.45,0.0,0.0],
	"vinish_bungalow":[-7.5,-4.5,7.5,4.5,0.0,0.8975,0.0,0.30],
	"vinish_cottage":[-4.2,-2.8,4.2,2.8,0.0,0.29,0.0,0.0],
	"vinish_container":[-6.1,-1.22,6.11,1.22,1.3,0.9275,0.0,0.30],
}
const INSET:float=0.025

static func source_rect(id:String)->Rect2:
	var row:Array=WALLS[id]
	var a:=Vector2(row[0],row[1])
	return Rect2(a,Vector2(row[2],row[3])-a)

static func local_rect(lot:Dictionary)->Rect2:
	var id:String=lot.get("external_asset","")
	if not WALLS.has(id):return Rect2(-lot.footprint*0.5,lot.footprint)
	var row:Array=WALLS[id]
	var original:Rect2=source_rect(id)
	var center:=Vector2(row[4],row[5])
	var factor:float=float(lot.external_scale)
	var front:Vector2=lot.facing
	# Godot Y rotation: local X -> (cos yaw,-sin yaw), Z -> facing.
	var side:=Vector2(front.y,-front.x)
	var delta:Vector2=(original.get_center()-center)*factor
	var at:Vector2=side*delta.x+front*delta.y
	var size:Vector2=(side.abs()*original.size.x+front.abs()*original.size.y)*factor
	return Rect2(at-size*0.5,size)

static func world_rect(lot:Dictionary)->Rect2:
	var local:Rect2=local_rect(lot)
	return Rect2(lot.position+local.position,local.size)

static func contact_y(lot:Dictionary)->float:
	var id:String=lot.get("external_asset","")
	if not WALLS.has(id):return float(lot.floor_y)
	var row:Array=WALLS[id]
	return float(lot.floor_y)+maxf(0.0,float(row[7])-float(row[6]))*float(lot.external_scale)

static func support_rect(lot:Dictionary)->Rect2:
	return local_rect(lot).grow(-INSET)

static func assembly_rects(kind:String,size:Vector3)->Array[Rect2]:
	# These match scale_assembly.gd's actual wall/block unions.
	if kind in ["clinic","school"]:
		var width:float=size.x*(0.27 if kind=="clinic" else 0.29)
		var depth:float=size.z*(0.88 if kind=="clinic" else 1.0)
		var center_depth:float=size.z*(1.0 if kind=="clinic" else 0.54)
		return [Rect2(-size.x*0.5,-size.z*0.5,width,depth).grow(-INSET),Rect2(size.x*0.5-width,-size.z*0.5,width,depth).grow(-INSET),Rect2(-size.x*0.5+width,-size.z*0.5,size.x-2.0*width,center_depth).grow(-INSET)]
	return [Rect2(-size.x*0.5,-size.z*0.5,size.x,size.z).grow(-INSET)]
