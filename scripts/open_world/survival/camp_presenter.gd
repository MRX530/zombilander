extends Node3D
const TerrainPresenter = preload("res://scripts/open_world/terrain/chunk_presenter.gd")
const Survival = preload("res://scripts/open_world/survival/player_survival.gd")
const Supplies = preload("res://scripts/open_world/survivors/supply_sites.gd")
var nodes: Dictionary = {}
var levels: Dictionary = {}
var terrain: TerrainPresenter

func setup(value: TerrainPresenter) -> void:
	terrain = value

func sync(model: Survival,supplies: Supplies) -> void:
	for id in nodes.keys():
		if not supplies.active.has(id) or not model.refuge.camps.has(id):
			var node: Node3D = nodes[id]
			remove_child(node)
			node.queue_free()
			nodes.erase(id)
			levels.erase(id)
	for id in model.refuge.camps:
		if not supplies.active.has(id): continue
		var level: int = model.refuge.camps[id]
		if not nodes.has(id) or levels.get(id,0)!=level:
			if nodes.has(id):
				var old: Node3D = nodes[id]
				remove_child(old)
				old.queue_free()
			var node = Node3D.new()
			add_child(node)
			add_box(node,Vector3(0,0.12,0),Vector3(0.85,0.18,1.4),Color("#655b45"))
			add_box(node,Vector3(0.35,0.36,-0.5),Vector3(0.45,0.72,0.45),Color("#665542"))
			if level>=2:
				add_box(node,Vector3(-0.7,0.45,0),Vector3(0.12,0.9,1.65),Color("#81705b"))
				add_box(node,Vector3(0.7,0.45,0),Vector3(0.12,0.9,1.65),Color("#81705b"))
			nodes[id] = node
			levels[id] = level
		var p: Vector2 = supplies.active[id].position
		var local: Vector2 = terrain.origin.to_local(p)
		nodes[id].position = Vector3(local.x,terrain.field.height_at(p.x,p.y),local.y)

func add_box(parent: Node3D,at: Vector3,size: Vector3,tint: Color) -> void:
	var visual = MeshInstance3D.new()
	var mesh = BoxMesh.new()
	mesh.size = size
	visual.mesh = mesh
	var material = StandardMaterial3D.new()
	material.albedo_color = tint
	visual.material_override = material
	visual.position = at
	parent.add_child(visual)
