extends SceneTree
const Art = preload("res://scripts/open_world/terrain/vegetation_art.gd")
const Town = preload("res://scripts/open_world/terrain/town_dressing.gd")
const World = preload("res://scripts/open_world/chunk_world.gd")
const Height = preload("res://scripts/open_world/terrain/height_field.gd")
const Roads = preload("res://scripts/open_world/generation/road_network.gd")
var checks: int = 0
var failures: int = 0
func _initialize() -> void: call_deferred("run")
func check(ok: bool,label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+label)
func run() -> void:
	var shapes: Dictionary = {}
	for kind in ["shrub","shrub1","shrub2","tree","tree_alt","caribbean_palm"]:
		var mesh: ArrayMesh = Art.mesh_for(kind)
		var count: int = mesh.surface_get_array_len(0)/3
		check(count<=1200 and count>=70,"bounded botanical geometry: "+kind)
		check(not shapes.has(str(mesh.get_aabb())),"distinct botanical shape: "+kind)
		shapes[str(mesh.get_aabb())] = true
		print("BOTANICAL_ASSET ",kind," triangles=",count)
	for path in ["coastal_sprays.png","palm_fronds.png","coastal_bark.jpg","palm_bark.jpg"]:
		var resource: Texture2D = load("res://assets/textures/botanical_cc0/"+path)
		check(resource!=null and resource.get_width()<=1024 and resource.get_height()<=1024,"bounded texture: "+path)
		var config := ConfigFile.new()
		check(config.load("res://assets/textures/botanical_cc0/"+path+".import")==OK and config.get_value("params","mipmaps/generate",false),"mipmaps enabled: "+path)
	var world := World.new(194,2,64,World.Profile.TOWN_ID)
	var field := Height.new(194)
	var roads := Roads.new(194)
	var normals: int = 0
	for cell in [Vector2i.ZERO,Vector2i(-1,0),Vector2i(0,1)]:
		var layout: Dictionary = Town.cover_layout(cell,world.generate(cell),field,roads,194)
		for i in range(0,layout.grass.size(),60):
			var normal: Vector3 = layout.grass[i].get("litter_normal",Vector3.ZERO)
			check(normal.is_normalized() and normal.y>0.8,"grounded litter slope")
			normals += 1
	check(normals>0,"terrain-aligned litter samples")
	print("VISUAL_BOTANICAL ",JSON.stringify({"checks":checks,"failures":failures,"ground_samples":normals}))
	quit(0 if failures==0 else 1)
