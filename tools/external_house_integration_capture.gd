extends SceneTree
const World=preload("res://scripts/open_world/chunk_world.gd")
const Probe=preload("res://tools/external_site_probe.gd")
const Grid=preload("res://scripts/open_world/core/chunk_coordinates.gd")
const Metrics=preload("res://scripts/open_world/generation/architectural_scale.gd")
const Foot=preload("res://scripts/open_world/terrain/foundation_footprint.gd")
var output:String="/tmp/c1-integration"
func _initialize()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):output=arg.trim_prefix("--output=")
	call_deferred("run")
func fail(reason:String)->void:
	push_error("FAIL: "+reason)
	quit(1)
## Select a real standable exterior viewpoint, without changing gameplay
## cutaway or forcing a hidden building to appear. Keep the usual camera.
func clear_viewpoint(scene:Node3D,p:Vector2)->bool:
	var cell:Vector2i=Grid.cell_at(p)
	if not scene.presenter.presented.has(cell):return false
	var data:Dictionary=scene.presenter.world.active.get(cell,{})
	for lot in data.get("buildings",[]):
		var rect:=Rect2(lot.position-lot.footprint*0.5,lot.footprint)
		if rect.grow(0.55).has_point(p):return false
	var chunk:Node3D=scene.presenter.presented[cell]
	for tree in chunk.get_meta("trees",[]):
		if p.distance_to(tree.position)<0.9:return false
	for prop in chunk.get_meta("roadside_props",[]):
		if prop.solid and prop.rect.grow(0.55).has_point(p):return false
	return true

func gameplay_camera(scene:Node3D,p:Vector2)->void:
	var local:Vector2=scene.presenter.origin.to_local(p)
	scene.player.position=Vector3(local.x,scene.presenter.surface_height_at(p)+0.15,local.y)
	scene.camera_visibility.clear()
	scene.camera.position=scene.player.position+Vector3(13,15.5,13)
	scene.camera.look_at(scene.player.position+Vector3.UP*0.5)
	scene.camera.size=18.5
	scene.camera_visibility.step(scene.camera,scene.player.position,scene.presenter.presented,1.0)

func choose_campus_view(scene:Node3D,chosen:Dictionary,house:Node3D)->Dictionary:
	var front:Vector2=chosen.facing
	var entry:Vector2=chosen.position+front*(chosen.footprint.dot(front.abs())*0.5+1.4)
	var candidates:Array[Vector2]=[chosen.get("campus_hub",entry),chosen.position+chosen.footprint*0.5+Vector2(1.2,1.2)]
	var half:Vector2=chosen.footprint*0.5
	# Positive X/Z is the camera-facing side. Test multiple perimeter
	# positions, including corners, so adjacent lots cannot force a cutaway.
	for gap in [1.8,2.8,4.0]:
		for fraction in [0.0,0.35,-0.35,0.75,-0.75,1.0,-1.0]:
			candidates.append(chosen.position+Vector2(half.x+gap,half.y*fraction))
			candidates.append(chosen.position+Vector2(half.x*fraction,half.y+gap))
		candidates.append(chosen.position+half+Vector2.ONE*gap)
	for candidate in candidates:
		if not clear_viewpoint(scene,candidate):continue
		gameplay_camera(scene,candidate)
		var point:Vector3=house.global_position+Vector3.UP*minf(float(chosen.height)*0.5,5.0)
		var screen:Vector2=scene.camera.unproject_position(point)
		var visible_rect:=Rect2(Vector2.ZERO,Vector2(root.size)).grow(-12.0)
		if house.is_visible_in_tree() and not scene.camera.is_position_behind(point) and visible_rect.has_point(screen):
			return {"position":candidate}
	return {}

func run()->void:
	root.size=Vector2i(960,540)
	DirAccess.make_dir_recursive_absolute(output)
	var probe:=World.new(194,1,64,World.Profile.TOWN_ID)
	var chosen:Dictionary={}
	var target:String="vinish_boarded_house"
	var campus:bool=false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--asset="):target=arg.trim_prefix("--asset=")
		if arg=="--campus":campus=true
	chosen=Probe.find(probe,target,campus)
	if chosen.is_empty():fail("no generated external house");return
	var scene:Node3D=load("res://scenes/open_world_exploration.tscn").instantiate()
	scene.world_seed=194
	root.add_child(scene)
	var start:int=Time.get_ticks_msec()
	while scene.preparing and Time.get_ticks_msec()-start<120000:await process_frame
	if scene.preparing:fail("warmup");return
	scene.select_quality(2)
	scene.set_process(false)
	scene.set_physics_process(false)
	scene.presenter.prediction.enabled=false
	var view:Vector2=chosen.position+chosen.footprint*0.5+Vector2(1.2,1.2)
	if campus:view=chosen.campus_hub
	for i in range(80):
		scene.presenter.sync_at(view,25)
		if scene.presenter.presented.has(chosen.cell):
			if not campus or scene.presenter.presented.has(chosen.campus_cells[0]) and scene.presenter.presented.has(chosen.campus_cells[1]):break
		await process_frame
	var chunk:Node3D=scene.presenter.presented.get(chosen.cell)
	if chunk==null:fail("chunk not presented");return
	var house:Node3D
	for child in chunk.get_children():
		if child.get_meta("building_id","")==chosen.id:house=child;break
	if not is_instance_valid(house) or not house.has_node("ExternalHouse"):fail("natural asset absent");return
	var selected:Dictionary=choose_campus_view(scene,chosen,house)
	if selected.is_empty():fail("no clear gameplay camera viewpoint for "+target);return
	view=selected.position
	print("C7_VIEW ",target," actor=",view," facade=",chosen.facing)
	var local:Vector2=scene.presenter.origin.to_local(view)
	scene.player.position=Vector3(local.x,scene.presenter.surface_height_at(view)+0.15,local.y)
	for phase in ["day","night"]:
		scene.global_sim.clock.seconds=200 if phase=="day" else 650
		scene.hud_clock=1.0
		scene.update_view(false)
		gameplay_camera(scene,view)
		for frame in range(5):await process_frame
		await RenderingServer.frame_post_draw
		var img:Image=root.get_texture().get_image()
		if not house.is_visible_in_tree():fail("capture "+phase+" building hidden by camera cutaway");return
		if img==null or img.is_empty():fail("capture "+phase+" empty framebuffer");return
		var save_error:int=img.save_png(output.path_join(phase+".png"))
		if save_error!=OK:fail("capture "+phase+" PNG write error "+str(save_error));return
		print("C1_NATURAL_CAPTURE ",phase," ",chosen.id," ",chosen.position)
		if phase=="day":
			# Additional facade reference, rendered in the real scene with
			# the unchanged player. Camera is inspection-only, not gameplay.
			var front:Vector2=chosen.facing
			var side:=Vector2(front.y,-front.x)
			var wall:Rect2=Foot.world_rect(chosen)
			var door:Vector2=wall.get_center()+front*wall.size.dot(front.abs())*0.5
			var measured:bool=Metrics.DOORS.has(target)
			if measured:
				var row:Array=Metrics.DOORS[target]
				var source:Array=Foot.WALLS[target]
				door=chosen.position+(side*(float(row[2])-float(source[4]))+front*(float(row[3])-float(source[5])))*float(chosen.external_scale)
			var approach:Vector2=door+front*(chosen.footprint.dot(front.abs())*0.5-(door-chosen.position).dot(front)+0.9)
			var actor:Vector2=view
			var front_clear:bool=false
			for offset in [0.0,0.65,-0.65,1.3,-1.3]:
				var at:Vector2=approach+side*offset
				if clear_viewpoint(scene,at):actor=at;front_clear=true;break
			if not front_clear:actor=view
			var actor_local:Vector2=scene.presenter.origin.to_local(actor)
			var door_local:Vector2=scene.presenter.origin.to_local(door)
			scene.player.position=Vector3(actor_local.x,scene.presenter.surface_height_at(actor)+0.15,actor_local.y)
			var actor_height:float=0.0
			for child in scene.player.get_children():
				if child is CollisionShape3D and child.shape is CapsuleShape3D:actor_height=child.shape.height;break
			if not is_equal_approx(actor_height,Metrics.ACTOR_HEIGHT):fail("actor height changed");return
			var focus:Vector3=(scene.player.position+Vector3(door_local.x,Foot.contact_y(chosen),door_local.y))*0.5+Vector3.UP*1.05
			scene.camera_visibility.clear()
			var direction:Vector2=front if front_clear else (actor-chosen.position).normalized()
			scene.camera.position=focus+Vector3(direction.x*16.0,6.0,direction.y*16.0)+Vector3(side.x*2.5,0,side.y*2.5)
			scene.camera.look_at(focus)
			scene.camera.size=maxf(7.5,actor.distance_to(door)*1.6+4.5)
			for frame in range(5):await process_frame
			await RenderingServer.frame_post_draw
			var reference:Image=root.get_texture().get_image()
			if reference==null or reference.is_empty() or reference.save_png(output.path_join("scale-reference.png"))!=OK:fail("scale reference capture");return
			print("C7_REFERENCE ",JSON.stringify({"asset":target,"site":chosen.id,"measured_door":measured,"door_height":Metrics.door_height(target),"actor_height":actor_height,"actor_to_door_m":actor.distance_to(door),"front_clear":front_clear,"scale":chosen.external_scale}))
			gameplay_camera(scene,view)
		if campus:
			var center:Vector2=scene.presenter.origin.to_local(chosen.campus_bounds.get_center())
			var focus:=Vector3(center.x,chosen.floor_y,center.y)
			scene.camera_visibility.clear()
			scene.camera.position=focus+Vector3(45,58,45)
			scene.camera.look_at(focus)
			scene.camera.size=70.0
			for frame in range(5):await process_frame
			await RenderingServer.frame_post_draw
			# Overview is explicitly a separate inspection camera. Verify both
			# actual streamed pavilions are visible and inside its frustum.
			for member in chosen.campus_cells:
				var wing_chunk:Node3D=scene.presenter.presented.get(member)
				if wing_chunk==null:fail("overview missing chunk");return
				var found:bool=false
				for node in wing_chunk.get_children():
					if node.get_meta("campus_id","")!=chosen.campus_id or not node.has_meta("building_id"):continue
					var center_point:Vector3=node.global_position+Vector3.UP*float(chosen.height)*0.5
					var pixel:Vector2=scene.camera.unproject_position(center_point)
					if node.is_visible_in_tree() and not scene.camera.is_position_behind(center_point) and Rect2(Vector2.ZERO,Vector2(root.size)).has_point(pixel):found=true
				if not found:fail("overview missing visible wing "+str(member));return
			var overview:Image=root.get_texture().get_image()
			if overview==null or overview.is_empty():fail("campus overview empty framebuffer");return
			if overview.save_png(output.path_join(phase+"-overview.png"))!=OK:fail("campus overview PNG write");return
	scene.queue_free()
	for frame in range(6):await process_frame
	quit(0)
