extends SceneTree
const World = preload("res://scripts/open_world/chunk_world.gd")
const Presenter = preload("res://scripts/open_world/terrain/chunk_presenter.gd")
const Block = preload("res://scripts/open_world/terrain/scene15_block.gd")
const Yard = preload("res://scripts/open_world/terrain/yard_dressing.gd")
const Assembly = preload("res://scripts/open_world/scale/scale_assembly.gd")
var checks: int = 0
var failures: int = 0
func _initialize() -> void: call_deferred("run")
func check(ok: bool,label: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		push_error("FAIL: "+label)
func run() -> void:
	var presenter := Presenter.new()
	root.add_child(presenter)
	var world := World.new(194,2,64,World.Profile.TOWN_ID)
	presenter.setup(world)
	presenter.sync_at(Vector2(16,16),25)
	var courts: int=0
	var walls: int=0
	var buildings: int=0
	var flat: int=0
	var pieces: int=0
	var batches: int=0
	var area: float=0.0
	for cell in presenter.presented:
		var chunk: Node3D=presenter.presented[cell]
		var data: Dictionary=world.active[cell]
		var local_courts: Array=chunk.get_meta("scene15_courts",[])
		var local_walls: Array=chunk.get_meta("scene15_walls",[])
		check(Block.enabled(cell) or (local_courts.is_empty() and local_walls.is_empty()),"pilot scoped")
		if not Block.enabled(cell): continue
		check(local_courts==Block.layout(cell,data,presenter.roads),"deterministic courtyard layout")
		for court in local_courts:
			courts+=1
			area+=court.rect.get_area()
			for p in Block.corners(court.rect): check(presenter.roads.distance_at(p.x,p.y)>=5.94,"court clear of road")
		for wall in local_walls:
			walls+=1
			check(wall.rect in chunk.get_meta("town_solids",[]),"boundary registered in navigation")
			for p in Block.corners(wall.rect): check(Yard.clear_point(p,cell,data.buildings,chunk.get_meta("art_trees",[]),chunk.get_meta("roadside_props",[]),0.25),"boundary outside doors and objects")
		var solids: Array=chunk.find_children("ReferenceBoundarySolid*","StaticBody3D",false,false)
		check(solids.size()==local_walls.size(),"one physical collider per boundary")
		for body in solids:
			var shape: BoxShape3D=body.get_child(0).shape
			check(is_equal_approx(shape.size.y,0.76) and is_equal_approx(shape.size.x,0.32),"physical boundary matches masonry")
		for child in chunk.get_children():
			if not child is Assembly or not child.kind in ["house","shop"]: continue
			buildings+=1
			var detail: Node3D=child.get_node_or_null("ReferenceArchitecture")
			check(detail!=null and detail.get_meta("scene15_pieces",0)>=7 and detail.get_child_count()<=7,"new geometry grouped into bounded batches")
			pieces+=int(detail.get_meta("scene15_pieces",0))
			batches+=detail.get_child_count()
			if child.has_meta("scene15_flat_roof"):
				flat+=1
				check(child.get_meta("residential_roof_style")=="concrete_flat","flat concrete roof variant")
				var slab: bool=false
				for node in detail.get_children():
					for i in range(node.multimesh.instance_count):
						var transform: Transform3D=node.get_meta("scene15_transforms")[i]
						if DisplayServer.get_name()!="headless": check(node.multimesh.get_instance_transform(i).is_equal_approx(transform),"actual GPU instance transform matches geometry")
						if absf(transform.origin.y-(child.dimensions.y*0.73+0.12))<0.001 and transform.basis.x.length()>child.dimensions.x: slab=true
				check(slab,"full size actual slab in render batch")
				for node in child.get_children(): check(not node.has_meta("roof_style"),"old gabled roof removed")
			check(detail.find_children("*","CollisionObject3D",true,false).is_empty(),"attached facade leaves original structural colliders unchanged")
	check(buildings>=5 and courts>=4 and walls>=2 and flat>=2,"reference block materially populated")
	print("SCENE15_BLOCK ",JSON.stringify({"checks":checks,"failures":failures,"buildings":buildings,"courts":courts,"court_area_m2":area,"walls":walls,"flat_roofs":flat,"pieces":pieces,"batches":batches}))
	presenter.queue_free()
	await process_frame
	quit(0 if failures==0 else 1)
