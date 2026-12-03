extends SceneTree
const Layout = preload("res://scripts/open_world/generation/settlement_layout.gd")
const RoadNetwork = preload("res://scripts/open_world/generation/road_network.gd")
const Generator = preload("res://scripts/open_world/generation/chunk_generator.gd")
const Visual = preload("res://scripts/open_world/terrain/building_visual.gd")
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
	var layout = Layout.new(194)
	var same = Layout.new(194)
	var other = Layout.new(195)
	var roads = RoadNetwork.new(194)
	var seen: Dictionary = {}
	var kinds: Dictionary = {}
	var sample: Dictionary = {}
	var stable: bool = true
	var varied: bool = false
	var valid: bool = true
	var clear: bool = true
	var count: int = 0
	var infill: int = 0
	var enlarged: int = 0
	for x in range(-20,21):
		for z in range(-20,21):
			var cell = Vector2i(x,z)
			var data: Array[Dictionary] = layout.describe(cell)
			if data!=same.describe(cell): stable = false
			if data!=other.describe(cell): varied = true
			if data.size()>Layout.MAX_BUILDINGS: valid = false
			var origin: Vector2 = Vector2(cell)*32.0
			for item in data:
				count += 1
				if item.footprint!=item.get("legacy_footprint",item.footprint): enlarged += 1
				if item.get("architecture_revision",0)!=12: valid = false
				if int(str(item.id).get_slice(":",3))>=4: infill += 1
				if sample.is_empty(): sample = item
				kinds[item.kind] = true
				if seen.has(item.id): valid = false
				seen[item.id] = true
				var p: Vector2 = item.position
				var half: Vector2 = item.footprint*0.5
				var local: Vector2 = p-origin
				if local.x-half.x<0.0 or local.y-half.y<0.0 or local.x+half.x>32.0 or local.y+half.y>32.0: valid = false
				if item.floor_y<=item.foundation_y or item.floor_y-item.foundation_y>2.0 or not is_equal_approx(item.facing.length(),1.0): valid = false
				for dx in [-1.0,0.0,1.0]:
					for dz in [-1.0,0.0,1.0]:
						if roads.reserved(p.x+float(dx)*half.x,p.y+float(dz)*half.y,0.8): clear = false
			for i in range(data.size()):
				for j in range(i+1,data.size()):
					var a: Dictionary = data[i]
					var b: Dictionary = data[j]
					var delta: Vector2 = (a.position-b.position).abs()
					var limit: Vector2 = (a.footprint+b.footprint)*0.5
					if delta.x<limit.x and delta.y<limit.y: valid = false
	check(stable and varied,"seed reproducibility and diversity")
	check(count>50 and kinds.size()==3,"distributed buildings and three types")
	check(infill>0 and layout.neighborhood_at(Vector2(16,16))>layout.neighborhood_at(Vector2(80,80)),"infill around settlement nuclei")
	check(valid,"unique IDs, bounds, foundation and non-overlap")
	check(enlarged>0,"old parcels upgraded without deleting sites")
	check(clear,"plots preserve road clearance")
	if not sample.is_empty():
		check(Generator.generate(194,sample.cell).buildings==layout.describe(sample.cell),"chunk exposes building data")
		var node = Visual.new()
		root.add_child(node)
		node.setup(sample)
		var local: Vector2 = sample.position-Vector2(sample.cell)*32.0
		check(node.position.is_equal_approx(Vector3(local.x,sample.floor_y,local.y)),"chunk-local building position")
		check(node.get_child_count()>=12 and node.get_child(0) is MeshInstance3D,"detailed exterior geometry")
		check(not node.detail_batches.is_empty() or not node.details.is_empty(),"near detail present")
		node.set_detail(false)
		var hidden: bool = true
		for batch in node.detail_batches:
			if batch.visible: hidden = false
		for detail in node.details:
			if detail.visible: hidden = false
		check(hidden,"detail LOD hides trim")
		check(not node.facade_batches.is_empty(),"facade geometry batched")
		check(node.architecture_detail.part_count>=20 and node.architecture_detail.part_count<=150 and not node.architecture_detail.visible,"bounded architectural detail respects LOD")
		node.queue_free()
		await process_frame
	else:
		check(false,"building sample required")
	print("Open world settlements: %d checks, %d failures" % [checks,failures])
	quit(0 if failures==0 else 1)
