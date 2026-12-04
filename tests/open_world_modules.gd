extends SceneTree
const Grid = preload("res://scripts/open_world/core/chunk_coordinates.gd")
const Generator = preload("res://scripts/open_world/generation/chunk_generator.gd")
const State = preload("res://scripts/open_world/persistence/chunk_state.gd")
const Streamer = preload("res://scripts/open_world/streaming/chunk_streamer.gd")
const NoiseField = preload("res://scripts/open_world/perception/noise_field.gd")
const Population = preload("res://scripts/open_world/population/zombie_population.gd")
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
	check(Grid.cell_at(Vector2(-32,32))==Vector2i(-1,1),"grid boundaries")
	check(Generator.generate(13,Vector2i.ZERO)==Generator.generate(13,Vector2i.ZERO),"generation repeatability")
	var state = State.new(13)
	var streamer = Streamer.new(1)
	streamer.stream(state,Vector2.ZERO,0)
	check(state.active.is_empty(),"zero budget")
	streamer.stream(state,Vector2.ZERO,20)
	check(state.active.size()==9,"streamer window")
	streamer.stream(state,Vector2(1000,0),1)
	check(state.active.size()==1,"streamer unload")
	var noise = NoiseField.new()
	for i in range(40):
		noise.report_activity(Vector2(i,0),1,false)
	check(noise.sounds.size()==32,"noise capacity")
	check(not noise.strongest_at(Vector2(39,0)).is_empty(),"near noise")
	check(noise.strongest_at(Vector2(900,900)).is_empty(),"distant silence")
	noise.advance(3.1)
	check(noise.sounds.is_empty(),"noise expiry")
	state.active.clear()
	state.load_cell(Vector2i.ZERO)
	state.active[Vector2i.ZERO].zombies = {"test":{"position":Vector2(4,4),"target":Vector2(4,4),"memory":0.1}}
	state.dirty[Vector2i.ZERO] = true
	var population = Population.new()
	population.step(state,noise,0.25)
	check(state.active[Vector2i.ZERO].zombies["test"].memory==0.0,"memory expires")
	check(state.kill(Vector2i.ZERO,"test"),"kill existing actor")
	state.unload_cell(Vector2i.ZERO)
	state.load_cell(Vector2i.ZERO)
	check(state.population()==0,"empty population stays empty")
	var restored = State.new()
	check(restored.restore(state.snapshot()),"snapshot restore")
	restored.load_cell(Vector2i.ZERO)
	check(restored.population()==0,"persisted death")
	check(not restored.restore({"version":1,"seed":13,"populations":{"invalid":{}}}),"invalid chunk rejected")
	check(restored.population()==0,"invalid restore leaves state intact")
	print("Open world modules: %d checks, %d failures" % [checks,failures])
	quit(0 if failures==0 else 1)
