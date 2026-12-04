extends SceneTree
const Nav = preload("res://scripts/navigation.gd")
const AINavigation = preload("res://scripts/ai_navigation.gd")
const Checkpoint = preload("res://scripts/checkpoint.gd")
var checks = 0
var failures = 0
func check(ok: bool,label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+label)
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var game = load("res://scenes/arena.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.checkpoint_path = "user://solid-environment.cfg"
	Checkpoint.erase(game.checkpoint_path)
	game.start_game(1)
	await process_frame
	for i in range(8): await physics_frame
	var rects = game.ai_navigation.all_rects()
	check(game.arena.detail.vehicles.size()==3,"three complete vehicle types")
	for vehicle in game.arena.detail.vehicles:
		check(vehicle.meshes>=4 and vehicle.size.y>0.8 and vehicle.body is StaticBody3D,"complete vehicle wheels and hull")
	var groups = {}
	for prop in game.arena.solid_props:
		groups[prop.label] = true
		var center: Vector3 = prop.rect[0]
		var half: Vector2 = prop.rect[1]
		check(Nav.blocked(center+Vector3(-half.x-0.5,0,0),center+Vector3(half.x+0.5,0,0),rects),"nav solid "+prop.label)
		var query = PhysicsRayQueryParameters3D.create(center+Vector3(0,prop.body.position.y+0.1,0),center+Vector3(0,-0.05,0),1)
		var hit = game.get_world_3d().direct_space_state.intersect_ray(query)
		# Cast from above, otherwise a ray starting inside a solid is ignored.
		query.from = center+Vector3(0,prop.size.y+0.15,0)
		hit = game.get_world_3d().direct_space_state.intersect_ray(query)
		check(not hit.is_empty() and hit.collider==prop.body,"physical collider "+prop.label)
	for label in ["pickup","sports","truck","Crate","Barrel","Lamp","Fence","Furniture","Cache"]:
		check(groups.has(label),"solid category "+label)
	var car = game.arena.detail.vehicles[0]
	var center: Vector3 = car.node.position
	var start = center+Vector3(0,0,4)
	game.player.position = start
	game.motion.reset()
	await physics_frame
	# Test actual CharacterBody3D instead of only geometric hitboxes.
	for i in range(100):
		await physics_frame
		game.player.velocity = Vector3(0,0,-5)
		game.player.move_and_slide()
	check(game.player.position.z>center.z+car.size.z*0.5,"player cannot walk through pickup")
	check(game.player.position.z<start.z-0.5,"player actually reaches pickup")
	var from = center+Vector3(0,0,4)
	var target = center-Vector3(0,0,4)
	var state = {}
	var position = from
	var crossed = false
	for i in range(500):
		var waypoint = game.ai_navigation.steer(position,target,state,1.0/30.0)
		var next = AINavigation.move_safe(position,(waypoint-position).limit_length(4.0/30.0),rects)
		if Nav.blocked(position,next,rects): crossed = true
		position = next
		if position.distance_to(target)<0.5: break
	check(not crossed and position.distance_to(target)<0.6,"AI walks around vehicle")
	check(game.district.ray_distance(from,Vector3.FORWARD,8.0)<4.0,"projectile blocked by vehicle")
	check(not Nav.blocked(Vector3(0,0,16),Vector3(0,0,20),rects),"fence opening remains accessible")
	check(Nav.blocked(Vector3(-8,0,16),Vector3(-8,0,20),rects),"fence rail blocks")
	var relocated = Nav.free_point(center,rects)
	check(relocated.distance_to(center)>0.5 and not Nav.blocked(relocated,relocated,rects),"legacy position relocated outside car")
	game.add_pickup(center,true)
	check(not Nav.blocked(game.pickups.back().node.position,game.pickups.back().node.position,rects),"loot outside obstacles")
	Checkpoint.erase(game.checkpoint_path)
	game.queue_free()
	await process_frame
	print("Solid environment: %d checks, %d failures" % [checks,failures])
	quit(0 if failures==0 else 1)
