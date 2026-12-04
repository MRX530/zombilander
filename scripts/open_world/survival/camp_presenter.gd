extends Node3D
const TerrainPresenter = preload("res://scripts/open_world/terrain/chunk_presenter.gd")
const Survival = preload("res://scripts/open_world/survival/player_survival.gd")
const Supplies = preload("res://scripts/open_world/survivors/supply_sites.gd")
var nodes: Dictionary = {}
var levels: Dictionary = {}
var module_keys: Dictionary = {}
var terrain: TerrainPresenter
var lantern_material: StandardMaterial3D

func setup(value: TerrainPresenter) -> void:
	terrain = value

func sync(model: Survival,supplies: Supplies,hour: float = 12.0) -> void:
	var lit := hour>=18.0 or hour<6.0
	for id in nodes.keys():
		if not supplies.active.has(id) or not model.refuge.camps.has(id):
			var node: Node3D = nodes[id]
			remove_child(node)
			node.queue_free()
			nodes.erase(id)
			levels.erase(id)
			module_keys.erase(id)
	for id in model.refuge.camps:
		if not supplies.active.has(id): continue
		var level: int = model.refuge.camps[id]
		var modules: Dictionary = model.campsystems.records.get(id,{}).get("modules",{})
		var signature: int = hash(modules)
		if not nodes.has(id) or levels.get(id,0)!=level or module_keys.get(id,-1)!=signature:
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
			for module in modules:
				add_module(node,module)
			var lantern := MeshInstance3D.new()
			var glass := SphereMesh.new()
			glass.radius = 0.105
			glass.height = 0.21
			lantern.mesh = glass
			if lantern_material==null:
				lantern_material = StandardMaterial3D.new()
				lantern_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				lantern_material.albedo_color = Color("#ffba63")
			lantern.material_override = lantern_material
			lantern.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			lantern.position = Vector3(0.35,0.82,-0.5)
			node.add_child(lantern)
			node.set_meta("lantern",lantern)
			nodes[id] = node
			levels[id] = level
			module_keys[id] = signature
		nodes[id].get_meta("lantern").visible = lit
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

func add_module(node: Node3D,module: String) -> void:
	# Low-cost functional modules arranged around the existing camp.
	match module:
		"storage": add_box(node,Vector3(-1.15,0.35,-0.6),Vector3(0.65,0.7,0.65),Color("#66543e"))
		"workbench": add_box(node,Vector3(1.20,0.65,-0.7),Vector3(0.85,0.18,0.58),Color("#9a8061"))
		"garden":
			add_box(node,Vector3(-1.1,0.08,1.25),Vector3(1.1,0.15,0.8),Color("#534631"))
			for x in [-1.45,-1.1,-0.75]: add_box(node,Vector3(x,0.22,1.25),Vector3(0.17,0.28,0.35),Color("#708444"))
		"coop": add_box(node,Vector3(1.1,0.36,1.25),Vector3(0.85,0.72,0.70),Color("#a39170"))
		"collector": add_box(node,Vector3(-1.15,0.43,-1.45),Vector3(0.55,0.86,0.55),Color("#576e78"))
		"generator": add_box(node,Vector3(1.15,0.35,-1.55),Vector3(0.7,0.7,0.55),Color("#535957"))
		"clinic": add_box(node,Vector3(0,0.50,-1.55),Vector3(0.70,0.9,0.60),Color("#b5b6a4"))
