extends RefCounted
const Grid = preload("res://scripts/open_world/core/chunk_coordinates.gd")
## Claims persist even when chunks unload. Capture requires sustained occupation.
const CAPTURE_TIME: float = 15.0
var owners: Dictionary = {}
var contests: Dictionary = {}

func claim(cell: Vector2i,faction: String) -> bool:
	if faction=="" or owners.has(cell): return false
	owners[cell] = faction
	return true

func update(actors: Dictionary,dt: float,hostile: Callable,scope: Dictionary = {}) -> void:
	var presence: Dictionary = {}
	for actor in actors.values():
		var faction: String = actor.get("faction","")
		if faction=="": continue
		var cell: Vector2i = Grid.cell_at(actor.position)
		if not presence.has(cell): presence[cell] = {}
		presence[cell][faction] = int(presence[cell].get(faction,0))+1
	for cell in contests.keys():
		if (scope.is_empty() or scope.has(cell)) and not presence.has(cell): contests.erase(cell)
	for cell in presence:
		var owner: String = owners.get(cell,"")
		if owner=="": continue
		var groups: Dictionary = presence[cell]
		if groups.has(owner) or groups.size()!=1:
			contests.erase(cell)
			continue
		var challenger: String = groups.keys()[0]
		if not bool(hostile.call(owner,challenger)):
			contests.erase(cell)
			continue
		var progress: Dictionary = contests.get(cell,{"faction":challenger,"seconds":0.0})
		if progress.faction!=challenger: progress = {"faction":challenger,"seconds":0.0}
		progress.seconds += dt
		if progress.seconds>=CAPTURE_TIME:
			owners[cell] = challenger
			contests.erase(cell)
		else: contests[cell] = progress
