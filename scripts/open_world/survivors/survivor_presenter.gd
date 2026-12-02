extends Node3D
const Visual = preload("res://scripts/character_visual.gd")
const Population = preload("res://scripts/open_world/survivors/survivor_population.gd")
const TerrainPresenter = preload("res://scripts/open_world/terrain/chunk_presenter.gd")
var actors: Dictionary = {}
var capacity: int = 10
var population: Population
var terrain: TerrainPresenter

func setup(model: Population,presenter: TerrainPresenter) -> void:
	population = model
	terrain = presenter
	if OS.has_feature("mobile"): capacity = 5

func sync_visuals(focus: Vector2,delta: float) -> void:
	var candidates: Array[Dictionary] = []
	for id in population.active:
		var actor: Dictionary = population.active[id]
		var distance: float = focus.distance_squared_to(actor.position)
		if distance<=23.0*23.0: candidates.append({"id":id,"distance":distance})
	candidates.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		if a.distance!=b.distance: return a.distance<b.distance
		return a.id<b.id)
	var wanted: Dictionary = {}
	for i in range(mini(capacity,candidates.size())):
		wanted[candidates[i].id] = true
	for id in actors.keys():
		if not wanted.has(id):
			var node: Node3D = actors[id]
			remove_child(node)
			node.queue_free()
			actors.erase(id)
	var created: int = 0
	for id in wanted:
		var actor: Dictionary = population.active[id]
		var p: Vector2 = actor.position
		var local: Vector2 = terrain.origin.to_local(p)
		var at = Vector3(local.x,terrain.field.height_at(p.x,p.y),local.y)
		if not actors.has(id):
			if created>=1: continue
			var body = Node3D.new()
			add_child(body)
			var visual = Visual.new()
			body.add_child(visual)
			visual.configure(false,posmod(hash(id),4))
			body.position = at
			actors[id] = body
			created += 1
		var body: Node3D = actors[id]
		var moving: bool = body.position.distance_to(at)>0.005
		body.position = at
		var facing: Vector2 = actor.facing
		body.rotation.y = atan2(-facing.x,-facing.y)
		var visual: Visual = body.get_child(0)
		if population.attacks.has(id): visual.strike(0,0.10,0.22)
		visual.animate(moving,delta,1.0)
