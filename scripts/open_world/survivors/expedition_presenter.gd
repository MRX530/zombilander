extends Node3D
const Grid = preload("res://scripts/open_world/core/chunk_coordinates.gd")
const Visual = preload("res://scripts/character_visual.gd")
const Model = preload("res://scripts/open_world/simulation/road_expeditions.gd")
const Terrain = preload("res://scripts/open_world/terrain/chunk_presenter.gd")
const DISPLAY_RANGE := 30.0
const CARGO_LABELS := {"food":"comida","water":"agua","wood":"madera","scrap":"chatarra","cloth":"tela"}
var groups: Dictionary = {}

func sync(model: Model,terrain: Terrain,focus: Vector2,fraction: float,delta: float) -> void:
	for kind in Model.GOODS:
		var show_group := false
		var lead: Dictionary = {}
		if model.trips.has(kind):
			lead = model.sample(kind,fraction)
			show_group = focus.distance_squared_to(lead.position)<=DISPLAY_RANGE*DISPLAY_RANGE and terrain.presented.has(Grid.cell_at(lead.position))
		if not show_group:
			for member in groups.get(kind,[]):
				member.hide()
				member.remove_meta("previous_world")
			continue
		if not groups.has(kind): groups[kind] = make_group(kind)
		var group: Array = groups[kind]
		var trip: Dictionary = model.trips[kind]
		for i in range(group.size()):
			var node: Node3D = group[i]
			var pose: Dictionary = lead if i==0 else model.sample(kind,fraction,2.1)
			var at: Vector2 = pose.position
			var local: Vector2 = terrain.origin.to_local(at)
			node.position = Vector3(local.x,terrain.field.height_at(at.x,at.y),local.y)
			node.rotation.y = atan2(-pose.heading.x,-pose.heading.y)
			var actor: Visual = node.get_child(0)
			var previous: Vector2 = node.get_meta("previous_world",at)
			var speed: float = previous.distance_to(at)/maxf(delta,0.001)
			node.set_meta("previous_world",at)
			actor.animate_world_actor(speed,delta)
			actor.apply_animation_lod(focus.distance_squared_to(at),delta)
			node.show()
			if i==0:
				var label: Label3D = node.get_node("TravelNotice")
				label.visible = focus.distance_squared_to(at)<100.0
				var title := "Caravana de abasto" if kind==Model.TRADE else ("Recolectores de regreso" if trip.returning else "Grupo de saqueo")
				label.text = "%s · %d de %s" % [title,trip.cargo,CARGO_LABELS[trip.item]] if trip.cargo>0 else title

func make_group(kind: String) -> Array:
	var group: Array[Node3D] = []
	var sack_material := StandardMaterial3D.new()
	sack_material.albedo_color = Color("#7e6344") if kind==Model.TRADE else Color("#5d6851")
	var sack := BoxMesh.new()
	sack.size = Vector3(0.38,0.42,0.22)
	sack.material = sack_material
	for i in range(2):
		var body := Node3D.new()
		add_child(body)
		var actor := Visual.new()
		body.add_child(actor)
		actor.configure_world_human(0 if kind==Model.TRADE and i==0 else i+1)
		var cargo := MeshInstance3D.new()
		cargo.mesh = sack
		cargo.position = Vector3(0,1.16,0.24)
		cargo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.add_child(cargo)
		# The realistic rig already carries authored equipment. Avoid a cube
		# intersecting its backpack or body; cargo counts remain in the label.
		cargo.visible = not actor.realistic_human
		if i==0:
			var label := Label3D.new()
			label.name = "TravelNotice"
			label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			label.position.y = 2.05
			label.font_size = 25
			label.pixel_size = 0.007
			label.modulate = Color("#efdbaf")
			body.add_child(label)
		group.append(body)
	return group
