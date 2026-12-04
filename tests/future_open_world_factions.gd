extends SceneTree
const Factions = preload("res://scripts/factions.gd")
const Director = preload("res://scripts/wave_director.gd")
var failures = 0
func check(ok: bool,label: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: "+label)
func _initialize() -> void:
	var raid_plan = Director.make_plan(5,1,123,1,[1])
	check(raid_plan.kinds.count(4)==2 and raid_plan.kinds.count(3)==1,"faction raid does not replace boss")
	var sim = Factions.new()
	sim.advance_day(1,123)
	var faction_snapshot = sim.snapshot()
	sim.advance_day(1,456)
	check(sim.snapshot()==faction_snapshot,"faction day runs once")
	var sim_copy = Factions.new()
	check(sim_copy.restore(faction_snapshot) and sim_copy.snapshot()==faction_snapshot,"faction persistence")
	check(sim.bilateral(0,1)==sim.bilateral(1,0),"bilateral symmetry")
	for day in range(2,30):
		sim.advance_day(day,123)
	check(Factions.valid_snapshot(sim.snapshot()),"long faction simulation remains bounded")
	check(not sim.last_event.is_empty(),"autonomous diplomatic event")
	quit(0 if failures==0 else 1)
