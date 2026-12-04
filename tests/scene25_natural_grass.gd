extends SceneTree
const Grass = preload("res://scripts/open_world/terrain/natural_grass.gd")
const Cover = preload("res://scripts/open_world/terrain/ground_cover_visual.gd")
const Town = preload("res://scripts/open_world/terrain/town_dressing.gd")
const World = preload("res://scripts/open_world/chunk_world.gd")
const Roads = preload("res://scripts/open_world/generation/road_network.gd")
const Height = preload("res://scripts/open_world/terrain/height_field.gd")
const Yard = preload("res://scripts/open_world/terrain/yard_dressing.gd")
var checks: int = 0
var failures: int = 0
func _initialize() -> void: call_deferred("run")
func check(ok: bool,label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+label)
func run() -> void:
	var near_mesh := Grass.surface(true)
	var mid_mesh := Grass.surface(false)
	check(near_mesh.surface_get_array_len(0)==Grass.NEAR_CARDS*6,"near ribbon triangle budget")
	check(mid_mesh.surface_get_array_len(0)==Grass.MID_CARDS*6,"middle-distance triangle budget")
	check(near_mesh.get_aabb().size.y<=0.41 and near_mesh.get_aabb().size.y>0.25,"grass shorter than weeds")
	check(near_mesh.get_aabb().size.x>0.70 and near_mesh.get_aabb().size.z>0.70,"spread across the patch")
	check(Grass.surface(true)==near_mesh and Grass.surface(false)==mid_mesh,"shared immutable meshes")
	var image: Image = Grass.make_atlas()
	check(image.get_width()==Grass.ATLAS_WIDTH and image.has_mipmaps(),"blade atlas has mipmaps")
	check(image.get_pixel(0,0).a<0.01,"atlas transparent at upper edge")
	var total: int = 0
	for seed_value in [1,194,999]:
		var world := World.new(seed_value,2,64,World.Profile.TOWN_ID)
		var roads := Roads.new(seed_value)
		var field := Height.new(seed_value)
		for x in range(-2,3):
			for y in range(-2,3):
				var cell := Vector2i(x,y)
				var data: Dictionary = world.generate(cell)
				var layout: Dictionary = Town.cover_layout(cell,data,field,roads,seed_value)
				check(layout==Town.cover_layout(cell,data,field,roads,seed_value),"deterministic layout")
				check(layout.grass.size()<=Town.MAX_GRASS,"bounded patch count")
				for r in layout.grass:
					var p: Vector2 = r.position
					var d: Vector2 = roads.distances_at(p.x,p.y)
					var clear: bool = minf(d.x,d.y)>=4.0 and maxf(d.x,d.y)>=8.0 if r.get("roadside",false) else (minf(d.x,d.y)>=6.5 or (r.get("corner",false) and minf(d.x,d.y)>=4.05 and maxf(d.x,d.y)<=5.25))
					check(clear and Yard.clear_point(p,cell,data.buildings,[],[],0.8),"no road or entrance obstruction")
					check(absf(r.ground-Yard.surface_height(field,p))<0.001,"patch conforms to ground")
					if cell.x==1: check(absf(p.x-48.0)>=2.1,"crossing clear")
					total += 1
	var cover := Cover.new()
	root.add_child(cover)
	var world := World.new(194,2,64,World.Profile.TOWN_ID)
	var cell := Vector2i(-1,-1)
	var layout: Dictionary = Town.cover_layout(cell,world.generate(cell),Height.new(194),Roads.new(194),194)
	cover.setup(cell,layout)
	cover.set_detail(0,1.0)
	var batch: MultiMeshInstance3D = cover.batches.grass
	check(batch.multimesh.mesh==near_mesh and batch.multimesh.visible_instance_count==layout.grass.size(),"near uses fine mesh")
	cover.set_detail(1,1.0)
	check(batch.multimesh.mesh==mid_mesh and batch.multimesh.visible_instance_count<=ceili(layout.grass.size()*0.6),"mid uses cheap mesh")
	cover.set_detail(2,1.0)
	check(not batch.visible and batch.multimesh.visible_instance_count==0,"far uses ground texture")
	cover.set_detail(0,0.55)
	check(batch.multimesh.mesh==mid_mesh,"low quality chooses lightweight blades")
	check(cover.find_children("*","CollisionObject3D",true,false).is_empty(),"cover remains cosmetic")
	print("NATURAL_GRASS ",JSON.stringify({"checks":checks,"failures":failures,"patches":total,"near_triangles":near_mesh.surface_get_array_len(0)/3,"mid_triangles":mid_mesh.surface_get_array_len(0)/3}))
	cover.free()
	quit(0 if failures==0 else 1)
