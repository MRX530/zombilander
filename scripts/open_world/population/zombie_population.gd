extends RefCounted
const Grid = preload("res://scripts/open_world/core/chunk_coordinates.gd")
const State = preload("res://scripts/open_world/persistence/chunk_state.gd")
const NoiseField = preload("res://scripts/open_world/perception/noise_field.gd")

# Bounded simulation: only active zombies hear and move. Existing individuals
# migrate between loaded cells; their original cell never generates replacements.
func step(state: State,noise: NoiseField,delta: float) -> void:
	var dt: float = clampf(delta,0.0,0.25)
	if dt<=0.0: return
	var transfers: Array[Dictionary] = []
	for key in state.active.keys():
		var cell: Vector2i = key
		var zombies: Dictionary = state.active[cell].zombies
		for id in zombies.keys():
			var z: Dictionary = zombies[id]
			var p: Vector2 = z.position
			var event: Dictionary = noise.strongest_at(p)
			var old_memory: float = float(z.memory)
			if not event.is_empty():
				z.target = event.position
				z.memory = 5.0
			else:
				z.memory = maxf(0.0,old_memory-dt)
			if not event.is_empty() or float(z.memory)!=old_memory:
				state.dirty[cell] = true
			if z.memory<=0.0: continue
			var goal: Vector2 = z.target
			var next: Vector2 = p.move_toward(goal,1.4*dt)
			var destination: Vector2i = Grid.cell_at(next)
			if not state.active.has(destination):
				state.dirty[cell] = true
				continue
			z.position = next
			state.dirty[cell] = true
			if destination!=cell:
				transfers.append({"from":cell,"to":destination,"id":id,"zombie":z})
	for item in transfers:
		state.active[item.from].zombies.erase(item.id)
		state.active[item.to].zombies[item.id] = item.zombie
		state.dirty[item.from] = true
		state.dirty[item.to] = true
	noise.advance(dt)
