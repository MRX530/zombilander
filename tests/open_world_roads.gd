extends SceneTree
const RoadNetwork = preload("res://scripts/open_world/generation/road_network.gd")
const Generator = preload("res://scripts/open_world/generation/chunk_generator.gd")
const HeightField = preload("res://scripts/open_world/terrain/height_field.gd")
const BiomeField = preload("res://scripts/open_world/generation/biome_field.gd")
const Builder = preload("res://scripts/open_world/terrain/chunk_mesh.gd")
var checks: int = 0
var failures: int = 0
func check(ok: bool,label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+label)
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var roads = RoadNetwork.new(194)
	var same = RoadNetwork.new(194)
	var other = RoadNetwork.new(195)
	var continuous: bool = true
	var compatible: bool = true
	var intersections: bool = true
	var reproducible: bool = true
	var varies: bool = false
	for x in range(-12,13):
		for z in range(-12,13):
			var cell = Vector2i(x,z)
			var data: Dictionary = roads.describe(cell)
			var old_road: bool = posmod(x,4)==0 or posmod(z,4)==0
			if old_road!=(not data.routes.is_empty()): compatible = false
			if data!=same.describe(cell): reproducible = false
			if data!=other.describe(cell): varies = true
			if data.intersection!=(posmod(x,4)==0 and posmod(z,4)==0): intersections = false
			for route in data.routes:
				var axis: int = route.axis
				var next: Vector2i = cell+Vector2i(0,1) if axis==0 else cell+Vector2i(1,0)
				var found: bool = false
				for neighbor in roads.describe(next).routes:
					if neighbor.id==route.id and neighbor.start.is_equal_approx(route.end):
						found = true
				if not found: continuous = false
			if data.intersection:
				var center: Vector2 = (Vector2(cell)+Vector2(0.5,0.5))*32.0
				var d: Vector2 = roads.distances_at(center.x,center.y)
				if maxf(d.x,d.y)>RoadNetwork.HALF_WIDTH: intersections = false
	check(continuous,"routes join across every sampled boundary")
	check(compatible,"legacy road placement unchanged")
	check(intersections,"crossroads connect physically")
	check(reproducible and varies,"seeded reproducible road meanders")
	check(roads.describe(Vector2i(1,1)).routes.is_empty(),"non-road cell stays clear")
	var x: float = roads.centerline(0,0,48.0)
	check(is_equal_approx(roads.road_weight(x,48.0),1.0),"road center")
	check(roads.reserved(x+3.8,48.0) and not roads.reserved(x+10.0,48.0),"road and shoulder exclusion")
	check(roads.reserved(x+6.0,48.0,2.0),"building clearance")
	var ground = Color("#778255")
	check(roads.color_at(x,48.0,ground)==RoadNetwork.ROAD_COLOR,"asphalt color")
	check(roads.color_at(x+10.0,48.0,ground)==ground,"unaffected ground")
	var cell = Vector2i(0,-1)
	var generated: Dictionary = Generator.generate(194,cell)
	check(generated.road and generated.road_data==roads.describe(cell),"chunk metadata exposes road geometry")
	var field = HeightField.new(194)
	var regions = BiomeField.new(194)
	var a: Dictionary = Builder.build(field,cell,regions,roads)
	var b: Dictionary = Builder.build(field,Vector2i(0,0),regions,roads)
	var colors: PackedVector2Array = a.arrays[Mesh.ARRAY_TEX_UV2]
	var other_colors: PackedVector2Array = b.arrays[Mesh.ARRAY_TEX_UV2]
	var width: int = Builder.SEGMENTS+1
	var seam: bool = true
	var paved: bool = false
	for i in range(width):
		if not is_equal_approx(colors[(width-1)*width+i].x,other_colors[i].x): seam = false
	for distance in colors:
		if absf(distance.x)<RoadNetwork.HALF_WIDTH: paved = true
	check(seam and paved,"signed road distance continuous across chunks")
	var blank: Dictionary = Builder.build(field,Vector2i(1,1),regions,roads)
	var clear_uv: PackedVector2Array = blank.arrays[Mesh.ARRAY_TEX_UV2]
	check(clear_uv[0]==Vector2(64,64) and clear_uv[-1]==Vector2(64,64),"no false road in empty chunk")
	check(a.arrays[Mesh.ARRAY_INDEX].size()==1536,"no extra triangles")
	print("Open world roads: %d checks, %d failures" % [checks,failures])
	quit(0 if failures==0 else 1)
