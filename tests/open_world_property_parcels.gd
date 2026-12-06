extends SceneTree
const World=preload("res://scripts/open_world/chunk_world.gd")
const Layout=preload("res://scripts/open_world/generation/settlement_layout.gd")
const Property=preload("res://scripts/open_world/generation/property_parcels.gd")
const Roads=preload("res://scripts/open_world/generation/road_network.gd")
const Yards=preload("res://scripts/open_world/terrain/residential_yards.gd")
var checks:int=0
var failures:int=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1;push_error("FAIL: "+label)
func run()->void:
	var roads:=Roads.new(194)
	var sample:Array[Dictionary]=[
		{"id":"small","cell":Vector2i(1,1),"position":Vector2(40,40),"footprint":Vector2(6,6),"facing":Vector2.DOWN},
		{"id":"large","cell":Vector2i(1,1),"position":Vector2(54,53),"footprint":Vector2(10,10),"facing":Vector2.UP}]
	var synthetic:Dictionary=Property.plan(Vector2i(1,1),sample,[],roads)
	check(synthetic.size()==2 and synthetic.small.rect.get_area()<synthetic.large.rect.get_area(),"variable size follows building")
	check(not synthetic.small.rect.intersects(synthetic.large.rect),"independent property boundaries")
	sample.reverse()
	check(synthetic==Property.plan(Vector2i(1,1),sample,[],roads),"order-independent allocation")
	var world:=World.new(194,1,64,World.Profile.TOWN_ID)
	var layout:=Layout.new(194,world.profile)
	var cells:Array[Vector2i]=[]
	for x in range(-3,4):
		for z in range(-1,2):cells.append(Vector2i(x,z))
	for x in range(-12,13,4):
		for z in range(-12,13,4):
			var cell:=Vector2i(x,z)
			if cell not in cells:cells.append(cell)
	var counts:Dictionary={"approved":0,"pilot":0,"procedural":0,"needs_review":0,"courts":0,"fixtures":0}
	var issues:Array=[]
	for cell in cells:
		var data:Dictionary=world.generate(cell)
		var parcels:Dictionary=data.parcel_plan
		check(parcels.size()==data.buildings.size(),"one parcel per final site "+str(cell))
		check(data.buildings==layout.describe(cell),"no changes to approved descriptors "+str(cell))
		check(parcels==Property.plan(cell,data.buildings,data.secondary_streets,roads),"deterministic parcel plan")
		for lot in data.buildings:
			if not parcels.has(lot.id):continue
			var rec:Dictionary=parcels[lot.id]
			counts[rec.source]+=1
			check(rec.owner==lot.cell and rec.rect.encloses(Property.shell(lot)),"owner and full shell preserved")
			if rec.source=="approved":
				check(rec.rect==lot.get("parcel_rect",Property.shell(lot)) and rec.access==lot.get("parcel_access",lot.get("campus_paths",[])),"fixed reservations unchanged")
			if rec.status=="needs_review":
				counts.needs_review+=1
				if issues.size()<30:issues.append({"id":lot.id,"source":rec.source,"court":rec.court_reserved,"access":rec.access.size()})
			if rec.status=="allocated":
				check(Property.road_clear(rec.rect,roads),"allocated parcel avoids arterial")
				for other in data.buildings:
					if other.id==lot.id:continue
					for part in Property.fixed_parts(other):
						check(not rec.rect.intersects(part),"allocated property clear of neighboring rights")
						for path in rec.access:check(not path.intersects(part),"allocated approach clear of neighboring rights")
					if parcels[other.id].status=="allocated":
						check(not rec.rect.intersects(parcels[other.id].rect),"allocated property pair disjoint")
				for street in data.secondary_streets:check(not rec.rect.intersects(street.rect),"allocated parcel clear of secondary street")
			if lot.has("court_rect") and rec.court_reserved:
				counts.courts+=1
				check(rec.rect.encloses(lot.court_rect),"reserved court contained")
		if not data.town:
			for fixture in Yards.layout(cell,data,roads,194):
				counts.fixtures+=1
				check(parcels.has(fixture.site) and parcels[fixture.site].rect.encloses(fixture.rect),"regional fixture inside its own property")
	check(counts.pilot>0 and counts.procedural>0,"natural pilot and procedural coverage")
	var restored:=World.new()
	check(restored.restore(world.snapshot()),"world save roundtrip")
	check(restored.generate(Vector2i.ZERO).parcel_plan==world.generate(Vector2i.ZERO).parcel_plan,"stable property identity after restore")
	print("C7_2_PARCELS ",JSON.stringify({"checks":checks,"failures":failures,"cells":cells.size(),"counts":counts,"review":issues}))
	quit(0 if failures==0 else 1)
