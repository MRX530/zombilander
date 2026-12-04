extends SceneTree
const SPEC = preload("res://resources/open_world/scale_v3.tres")
const Assembly = preload("res://scripts/open_world/scale/scale_assembly.gd")
var failures := 0
var checks := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool,description: String) -> void:
	checks += 1
	if ok: return
	failures += 1
	push_error("FAIL: "+description)

func verify(kind: String,variant: int) -> void:
	var sample := Assembly.new()
	root.add_child(sample)
	sample.setup(SPEC,kind,variant)
	var measured := sample.visual_bounds()
	check(SPEC.fits_model(kind,variant,measured),"%s %d bounds: %s" % [kind,variant,str(measured)])
	check(sample.body_solid_count>0,"%s %d has solid geometry" % [kind,variant])
	if kind in ["door","double_door"]:
		var size: Vector3 = SPEC.dimensions(kind)
		for collider in sample.collision.get_children():
			var box: Vector3 = collider.shape.size
			var at: Vector3 = collider.position
			var clear: bool = absf(at.x)-box.x*0.5>=size.x*0.5-0.001 or at.y-box.y*0.5>=size.y-0.001
			check(clear,"frame keeps full clear passage")
	sample.free()

func run() -> void:
	for kind in SPEC.fixtures:
		verify(kind,0)
	for kind in SPEC.buildings:
		check(SPEC.buildings[kind].size()==5,kind+" has five variants")
		var heights: Dictionary = {}
		var footprints: Dictionary = {}
		for index in range(SPEC.buildings[kind].size()):
			var dimensions: Vector3 = SPEC.dimensions(kind,index)
			heights[dimensions.y] = true
			footprints[SPEC.footprint(kind,index)] = true
			verify(kind,index)
		check(heights.size()==5 and footprints.size()==5,kind+" has different heights and footprints")
	check(SPEC.fits_parcel("house",0,Vector2(8,6),PI*0.5),"quarter turn matches parcel")
	check(not SPEC.fits_parcel("house",0,Vector2(7,6),PI*0.5),"rotated footprint cannot spill onto a street")
	print("Scale contract: %d checks, %d failures" % [checks,failures])
	quit(0 if failures==0 else 1)
