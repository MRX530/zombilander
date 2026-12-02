extends SceneTree
const Visual = preload("res://scripts/character_visual.gd")
var failures = 0
func check(ok: bool,label: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: "+label)
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	for kind in [0,1,2,3,5,6]:
		var actor = Visual.new()
		root.add_child(actor)
		check(actor.configure(true,kind) and actor.native_rig,"zombie imported %d"%kind)
		check(actor.skeleton!=null and actor.walk_clip!=&"" and actor.attack_clip!=&"" and actor.death_clip!=&"","zombie animated")
		actor.queue_free()
	for kind in range(4):
		var actor = Visual.new()
		root.add_child(actor)
		check(actor.configure(false,kind) and actor.native_rig,"survivor imported %d"%kind)
		check(actor.skeleton!=null and actor.walk_clip!=&"" and actor.weapon_clips[0]!=&"","survivor animated")
		check(is_instance_valid(actor.imported_weapon),"imported bat")
		actor.set_weapon(1)
		check(is_instance_valid(actor.imported_weapon),"imported axe")
		actor.queue_free()
	await process_frame
	print("Apocalypse assets: ",failures," failures")
	quit(0 if failures==0 else 1)
