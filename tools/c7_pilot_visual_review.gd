extends SceneTree
const World=preload("res://scripts/open_world/chunk_world.gd")
func _initialize()->void:call_deferred("run")
func fail(reason:String)->void:
	push_error("FAIL: "+reason)
	quit(1)
func run()->void:
	root.size=Vector2i(1280,720)
	var probe:=World.new(194,1,64,World.Profile.TOWN_ID)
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
	var count:int=0
	var captured:int=0
	var actor_height:float=0.0
	for child in scene.player.get_children():
		if child is CollisionShape3D and child.shape is CapsuleShape3D:actor_height=child.shape.height;break
	if not is_equal_approx(actor_height,1.75):fail("actor scale");return
	for x in range(-3,4):
		for z in range(-1,2):
			var data:Dictionary=probe.generate(Vector2i(x,z))
			for lot in data.buildings:
				if lot.kind!="house" or not lot.get("scale_v3",false):continue
				if count not in [2,5,7,9,11,12,13,15,16,18]:
					count+=1
					continue
				var view:Vector2=lot.position+lot.footprint*.5+Vector2(1.2,1.2)
				var rec:Dictionary=data.parcel_plan.get(lot.id,{})
				if not rec.get("access",[]).is_empty():view=rec.access[0].get_center()
				for i in range(8):
					scene.presenter.sync_at(view,25)
					await process_frame
				var chunk:Node3D=scene.presenter.presented.get(lot.cell)
				if chunk==null:fail("missing chunk");return
				var house:Node3D
				for child in chunk.get_children():
					if child.get_meta("building_id","")==lot.id:house=child;break
				if not is_instance_valid(house):fail("target missing "+lot.id);return
				var found:bool=false
				for gap in [1.2,2.5,4.0]:
					if found:break
					for direction in [Vector2(1,1),Vector2(1,-1),Vector2(-1,1),Vector2(-1,-1)]:
						view=lot.position+direction*(lot.footprint*.5+Vector2.ONE*gap)
						var candidate:Vector2=scene.presenter.origin.to_local(view)
						scene.player.position=Vector3(candidate.x,scene.presenter.surface_height_at(view)+.15,candidate.y)
						scene.camera_visibility.clear()
						scene.camera.position=scene.player.position+Vector3(13,15.5,13)
						scene.camera.look_at(scene.player.position+Vector3.UP*.5)
						scene.camera.size=18.5
						scene.camera_visibility.step(scene.camera,scene.player.position,scene.presenter.presented,1.0)
						var point:Vector3=house.global_position+Vector3.UP*1.5
						if house.is_visible_in_tree() and not scene.camera.is_position_behind(point) and Rect2(Vector2.ZERO,Vector2(root.size)).grow(-30).has_point(scene.camera.unproject_position(point)):
							found=true;break
				if not found:fail("no visible target "+lot.id);return
				var local:Vector2=scene.presenter.origin.to_local(view)
				scene.player.position=Vector3(local.x,scene.presenter.surface_height_at(view)+.15,local.y)
				scene.global_sim.clock.seconds=200
				scene.hud_clock=1.0
				scene.update_view(false)
				scene.camera_visibility.clear()
				scene.camera.position=scene.player.position+Vector3(13,15.5,13)
				scene.camera.look_at(scene.player.position+Vector3.UP*.5)
				scene.camera.size=18.5
				scene.camera_visibility.step(scene.camera,scene.player.position,scene.presenter.presented,1.0)
				for i in range(5):await process_frame
				await RenderingServer.frame_post_draw
				var img:Image=root.get_texture().get_image()
				if img==null or img.is_empty() or img.save_png("res://build/c7-6/pilot-%02d.png"%count)!=OK:fail("capture");return
				print("C7_VISUAL_SITE ",JSON.stringify({"index":count,"id":lot.id,"footprint":str(lot.footprint),"access":str(rec.get("access",[])),"actor_height":actor_height}))
				captured+=1
				count+=1
	if captured!=10 or count!=22:fail("coverage");return
	print("C7_VISUAL_DONE ",captured)
	quit(0)
