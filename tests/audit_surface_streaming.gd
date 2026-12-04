extends SceneTree
const World = preload("res://scripts/open_world/chunk_world.gd")
const Builder = preload("res://scripts/open_world/terrain/chunk_mesh.gd")
const Height = preload("res://scripts/open_world/terrain/height_field.gd")
const Roads = preload("res://scripts/open_world/generation/road_network.gd")
const Town = preload("res://scripts/open_world/terrain/town_dressing.gd")
const Prediction = preload("res://scripts/open_world/streaming/chunk_prediction.gd")
const Coverage = preload("res://scripts/open_world/terrain/grass_coverage.gd")
var failures: int = 0
var checks: int = 0
func _initialize() -> void: call_deferred("run")
func check(ok: bool,label: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		push_error("FAIL: "+label)
func run() -> void:
	var field := Height.new(194)
	var noise := Coverage.field(194)
	var world := World.new(194,2,64,World.Profile.TOWN_ID)
	var roads := Roads.new(194)
	var timings: Array[float] = []
	for cell in [Vector2i.ZERO,Vector2i(-1,0),Vector2i(0,1)]:
		var data: Dictionary = world.generate(cell)
		check(data.town,"town cell")
		var start: int = Time.get_ticks_usec()
		var cover: Dictionary = Town.cover_layout(cell,data,field,roads,194)
		timings.append((Time.get_ticks_usec()-start)/1000.0)
		var thread := Thread.new()
		check(thread.start(Prediction.prepare.bind(194,cell,world.profile))==OK,"worker starts")
		var prepared: Dictionary = thread.wait_to_finish()
		check(prepared.cover==cover,"worker produces identical town layout")
		var mesh: Dictionary = prepared.mesh
		var colors: PackedColorArray = mesh.arrays[Mesh.ARRAY_COLOR]
		for i in range(colors.size()):
			var v: Vector3 = mesh.arrays[Mesh.ARRAY_VERTEX][i]
			check(is_equal_approx(colors[i].a,Coverage.sample(noise,mesh.origin.x+v.x,mesh.origin.y+v.z)),"terrain and placement share field")
	var a: Dictionary = Builder.build(field,Vector2i(-1,0))
	var b: Dictionary = Builder.build(field,Vector2i(0,0))
	for i in range(Builder.SEGMENTS+1):
		check(is_equal_approx(a.arrays[Mesh.ARRAY_COLOR][i*17+16].a,b.arrays[Mesh.ARRAY_COLOR][i*17].a),"coverage continuous at chunk seam")
	print("AUDIT_STREAM ",JSON.stringify({"checks":checks,"failures":failures,"main_thread_layout_ms":timings}))
	quit(0 if failures==0 else 1)
