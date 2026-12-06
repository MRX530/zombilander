extends SceneTree
const World=preload("res://scripts/open_world/chunk_world.gd")
const Property=preload("res://scripts/open_world/generation/property_parcels.gd")
const Roads=preload("res://scripts/open_world/generation/road_network.gd")
var failures:int=0
var checks:int=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1;push_error("FAIL: "+label)
func run()->void:
	var world:=World.new(194,1,64,World.Profile.TOWN_ID)
	var roads:=Roads.new(194)
	var cases:Dictionary={Vector2i(-2,-1):"building:-2:-1:0"}
	for cell in cases:
		var data:Dictionary=world.generate(cell)
		var id:String=cases[cell]
		var rec:Dictionary=data.parcel_plan.get(id,{})
		check(not rec.is_empty(),"site preserved "+id)
		if rec.is_empty():continue
		print("C7_ACCESS_CASE ",JSON.stringify({"id":id,"status":rec.status,"access":str(rec.access),"rect":str(rec.rect)}))
		check(rec.status=="allocated" and not rec.access.is_empty(),"access allocated "+id)
		for path in rec.access:
			var neighbor:=Vector2i(-2,0)
			var adjacent:Dictionary=world.generate(neighbor)
			for other in adjacent.buildings:
				for part in Property.fixed_parts(other):check(not path.intersects(part),"adjacent chunk clear "+id)
			check(path.size.x>=1.0 and path.size.y>=1.0,"metric approach "+id)
			for other in data.buildings:
				if other.id==id:continue
				for part in Property.fixed_parts(other):check(not path.intersects(part),"neighbor clear "+id)
		for lot in data.buildings:
			if lot.id==id:
				print("C7_ACCESS_GEOMETRY ",JSON.stringify({"id":id,"position":str(lot.position),"facing":str(lot.facing),"footprint":str(lot.footprint),"depth":lot.get("door_depth",0),"road_distances":str(roads.distances_at(lot.position.x,lot.position.y))}))
				check(rec.rect.encloses(Property.shell(lot)),"shell preserved "+id)
	print("C7_2_ACCESS ",JSON.stringify({"checks":checks,"failures":failures,"sites":cases.size()}))
	quit(0 if failures==0 else 1)
