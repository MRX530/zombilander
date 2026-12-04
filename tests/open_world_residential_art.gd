extends SceneTree
## Architectural geometry is bounded, cached and has no effect on collision.
const Roofs = preload("res://scripts/open_world/terrain/residential_roofs.gd")
const Assembly = preload("res://scripts/open_world/scale/scale_assembly.gd")
const Spec = preload("res://resources/open_world/scale_v3.tres")
const World = preload("res://scripts/open_world/chunk_world.gd")
const Presenter = preload("res://scripts/open_world/terrain/chunk_presenter.gd")
var checks: int = 0
var failures: int = 0
func _initialize() -> void: call_deferred("run")
func check(ok: bool,label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+label)
func run() -> void:
	var max_triangles: int = 0
	for index in range(5):
		var size: Vector3 = Spec.dimensions("house",index)
		size.y *= 0.27
		for style in range(1,4):
			var roof: MeshInstance3D = Roofs.roof(size,style)
			var repeat: MeshInstance3D = Roofs.roof(size,style)
			var aabb: AABB = roof.mesh.get_aabb()
			check((aabb.size-size).length()<0.01 and absf(aabb.position.y)<0.001,"roof stays in declared envelope")
			check(roof.mesh==repeat.mesh,"identical form shares mesh resource")
			var tris: int = 0
			for i in range(roof.mesh.get_surface_count()):
				var idx: int = roof.mesh.surface_get_array_index_len(i)
				tris += (idx if idx>0 else roof.mesh.surface_get_array_len(i))/3
			check(tris>100 and tris<=2000,"bounded corrugated geometry")
			max_triangles = maxi(max_triangles,tris)
			roof.free()
			repeat.free()
	var world := World.new(194,2,64,World.Profile.TOWN_ID)
	var presenter := Presenter.new()
	root.add_child(presenter)
	presenter.setup(world)
	presenter.sync_at(Vector2(16,16),25)
	var styles: Dictionary = {}
	var houses: int = 0
	for chunk in presenter.presented.values():
		for child in chunk.get_children():
			if not child is Assembly or child.kind!="house": continue
			houses += 1
			var id: String = child.get_meta("building_id")
			var style: String = child.get_meta("residential_roof_style","")
			styles[style] = int(styles.get(style,0))+1
			check(style==("concrete_flat" if child.has_meta("scene15_flat_roof") else (Roofs.NAMES[2] if child.get_meta("tropical_zinc",false) else Roofs.NAMES[Roofs.style_for(id)])),"deterministic real-world roof variant")
			check(child.world_detail.get_meta("residential_side_relief",false),"instantiated side relief")
			check(child.world_detail.has_meta("residential_shade_style"),"real facade has shade geometry")
			check(child.get_meta("scene09_eave_overhang",0.0)==0.20,"actual overhang on the world roof")
			check(child.world_detail.get_meta("scene09_canopy_projection",0.0)>=0.48,"deep canopy geometry exists")
			var pane_count: int = 0
			for panel_node in child.get_children():
				if panel_node is MeshInstance3D and panel_node.material_override is StandardMaterial3D and panel_node.material_override.albedo_color==Assembly.GLASS:
					check(absf(panel_node.position.z-(child.dimensions.z*0.5-0.080))<0.001,"pane recessed behind original facade")
					pane_count += 1
			check(pane_count>=2 and pane_count==child.get_meta("scene09_recessed_windows",0),"every facade pane has a matching wall recess")
			var painted: int = 0
			for node in child.get_children():
				if node is MeshInstance3D and node.material_override is ShaderMaterial: painted += 1
			check(painted>=4,"physical wall surfaces receive weathered paint")
			var original := Assembly.new()
			root.add_child(original)
			original.setup(Spec,"house",child.variant)
			# One additional foundation collider is already part of the world assembly.
			check(child.body_solid_count==original.body_solid_count+1,"unchanged structural colliders")
			for i in range(original.collision.get_child_count()):
				var a: CollisionShape3D = original.collision.get_child(i)
				var b: CollisionShape3D = child.collision.get_child(i)
				check(a.position==b.position and a.shape.size==b.shape.size,"same original structural collision geometry")
			original.free()
	check(houses>0 and styles.size()>=3,"three or more forms occur naturally in loaded town")
	presenter.queue_free()
	await process_frame
	print("RESIDENTIAL_ART ",JSON.stringify({"houses":houses,"styles":styles,"max_roof_triangles":max_triangles,"checks":checks,"failures":failures}))
	quit(0 if failures==0 else 1)
