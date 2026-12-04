extends SceneTree
const World = preload("res://scripts/open_world/chunk_world.gd")
const Presenter = preload("res://scripts/open_world/terrain/chunk_presenter.gd")
const Assembly = preload("res://scripts/open_world/scale/scale_assembly.gd")
var checks: int = 0
var failures: int = 0
func _initialize() -> void: call_deferred("run")
func check(ok: bool,label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+label)
func run() -> void:
	var presenter := Presenter.new()
	root.add_child(presenter)
	presenter.setup(World.new(194,2,64,World.Profile.TOWN_ID))
	presenter.sync_at(Vector2(16,16),25)
	var houses: int = 0
	var roofs: int = 0
	var types: Dictionary = {}
	var clutter: int = 0
	for cell in presenter.presented:
		var chunk = presenter.presented[cell]
		var positions: Array = chunk.get_meta("scene11_clutter",[])
		check(positions.size()<=10,"bounded clutter per sector")
		for p in positions:
			check(presenter.roads.distance_at(p.x,p.y)>=6.5,"clutter outside road and sidewalk")
		clutter += positions.size()
		for child in chunk.get_children():
			if not child is Assembly or child.kind!="house": continue
			houses += 1
			var facade := child.world_detail.get_node_or_null("AbandonedFacade") as MeshInstance3D
			check(facade!=null and facade.mesh!=null,"damage mesh on actual facade")
			if facade!=null:
				check(facade.mesh.get_faces().size()<=1800,"bounded damage triangles")
				check(facade.find_children("*","CollisionObject3D",true,false).is_empty(),"no damage collider")
			var type: String = child.world_detail.get_meta("scene11_window_damage","")
			check(type in ["shattered","boarded"],"window variant")
			types[type] = true
			for node in child.get_children():
				if not node.has_meta("roof_style"): continue
				if child.get_meta("tropical_zinc",false):
					check(node.get_meta("tropical_missing_sheets",0)==5 and node.get_node_or_null("RoofRepairPatch")==null,"cut zinc roof replaces sticker")
					var edge: float=node.get_meta("tropical_roof_edge")
					var count: int=node.get_meta("tropical_roof_count")
					var depth: float=node.get_meta("tropical_roof_depth")
					var cut_start: float=lerpf(-depth,depth,float(count-10)/count)
					var cut_end: float=lerpf(-depth,depth,float(count-5)/count)
					var cut_vertices: int=0
					for v in node.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
						if v.z>cut_start+0.01 and v.z<cut_end-0.01 and v.x>0.0:
							cut_vertices+=1
							check(v.x<edge*0.85,"actual open eave geometry")
					check(cut_vertices>0,"cut eave contains geometry")
					continue
				var expected: int = posmod(hash(child.get_meta("building_id")),4)
				var patch := node.get_node_or_null("RoofRepairPatch") as MeshInstance3D
				check((patch!=null)==(expected!=0),"deterministic patch selection")
				if patch==null: continue
				roofs += 1
				check(patch.mesh.get_faces().size()<=72,"bounded repair geometry")
				var bounds: AABB = node.mesh.get_aabb()
				for p in patch.mesh.get_faces():
					check(p.is_finite() and p.x>=bounds.position.x and p.x<=bounds.end.x and p.z>=bounds.position.z and p.z<=bounds.end.z,"finite vertex within roof footprint")
	check(houses>=10 and roofs>=5 and types.size()==2 and clutter>0,"natural town variation and clutter")
	print("SCENE11_DAMAGE ",JSON.stringify({"checks":checks,"failures":failures,"houses":houses,"roofs":roofs,"variants":types.keys(),"clutter":clutter}))
	presenter.queue_free()
	await process_frame
	quit(0 if failures==0 else 1)
