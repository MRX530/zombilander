extends SceneTree
const World=preload("res://scripts/open_world/chunk_world.gd")
const Yards=preload("res://scripts/open_world/terrain/residential_yards.gd")
const Roads=preload("res://scripts/open_world/generation/road_network.gd")
var checks:int=0
var failures:int=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1;push_error("FAIL: "+label)
func run()->void:
	var world:=World.new(194,1,64,World.Profile.TOWN_ID)
	var roads:=Roads.new(194)
	var fixtures:int=0
	var houses:int=0
	var covered:Dictionary={}
	for x in range(-3,4):
		for z in range(-1,2):
			var cell:=Vector2i(x,z)
			var d:Dictionary=world.generate(cell)
			for lot in d.buildings:
				if lot.kind=="house" and lot.get("scale_v3",false):houses+=1
			for record in Yards.layout(cell,d,roads,194):
				var rec:Dictionary=d.parcel_plan.get(record.site,{})
				if rec.get("source","")!="pilot":continue
				fixtures+=1
				covered[record.site]=true
				check(Yards.property_clear(record.rect,record.site,d),"pilot fixture inside property and clear of access")
				check(Yards.safe(record.rect,cell,d.buildings,roads,[]),"pilot fixture avoids buildings and roads")
	check(houses>0,"pilot houses actually sampled")
	check(fixtures>=3 and covered.size()>=2,"nonempty pilot yard coverage")
	print("C7_2_YARDS ",JSON.stringify({"checks":checks,"failures":failures,"pilot_fixtures":fixtures,"houses":houses,"covered":covered.size()}))
	quit(0 if failures==0 else 1)
