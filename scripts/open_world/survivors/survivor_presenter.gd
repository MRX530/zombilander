extends Node3D
const Heading = preload("res://scripts/open_world/perception/stable_heading.gd")
const Visual = preload("res://scripts/character_visual.gd")
const Combat = preload("res://scripts/open_world/survivors/survivor_combat.gd")
const Population = preload("res://scripts/open_world/survivors/survivor_population.gd")
const TerrainPresenter = preload("res://scripts/open_world/terrain/chunk_presenter.gd")
const ACTIVITY := {"return_home":"Volviendo al refugio","scavenge":"Buscando suministros",
	"inspect":"Trabajando","watch":"Vigilando","trade":"Comerciando","assist":"Atendiendo a un aliado",
	"deliver":"Repartiendo suministros","flee":"Huyendo","fight":"Defendiéndose"}
const DAY_DUTY := {"worker":"Trabajando","merchant":"Atendiendo el comercio","medic":"De guardia médica","guard":"Patrullando"}
var actors: Dictionary = {}
var pool: Array[Node3D] = []
var capacity: int = 10
var population: Population
var terrain: TerrainPresenter

func setup(model: Population,presenter: TerrainPresenter) -> void:
	population = model
	terrain = presenter
	if OS.has_feature("mobile"): capacity = 5

func sync_visuals(focus: Vector2,delta: float,excluded: Dictionary = {}) -> void:
	var candidates: Array[Dictionary] = []
	for id in population.active:
		if excluded.has(id): continue
		var actor: Dictionary = population.active[id]
		if not str(actor.get("sheltered_site","")).is_empty(): continue
		var distance: float = focus.distance_squared_to(actor.position)
		if distance<=23.0*23.0: candidates.append({"id":id,"distance":distance})
	candidates.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		if a.distance!=b.distance: return a.distance<b.distance
		return a.id<b.id)
	var wanted: Dictionary = {}
	var labeled: Dictionary = {}
	for i in range(mini(capacity,candidates.size())):
		wanted[candidates[i].id] = true
	for i in range(mini(3,candidates.size())):
		if candidates[i].distance<=64.0: labeled[candidates[i].id] = true
	for id in actors.keys():
		if not wanted.has(id):
			var node: Node3D = actors[id]
			node.hide()
			node.process_mode = Node.PROCESS_MODE_DISABLED
			node.get_child(0).cancel_strike()
			node.get_child(0).reset_animation_lod()
			node.get_child(0).set_frozen(true)
			pool.append(node)
			actors.erase(id)
	var created: int = 0
	for id in wanted:
		var actor: Dictionary = population.active[id]
		var p: Vector2 = actor.position
		var local: Vector2 = terrain.origin.to_local(p)
		var at = Vector3(local.x,terrain.surface_height_at(p),local.y)
		if not actors.has(id):
			if created>=1: continue
			var variant: int = posmod(hash(id),4)
			var fallback_body: Node3D
			for cached in pool:
				if int(cached.get_meta("variant",-1))==variant:
					fallback_body = cached
					break
			if fallback_body!=null:
				pool.erase(fallback_body)
				fallback_body.process_mode = Node.PROCESS_MODE_INHERIT
				fallback_body.get_child(0).set_frozen(false)
				fallback_body.show()
			else:
				if pool.size()+actors.size()>=capacity and not pool.is_empty():
					var expired: Node3D = pool.pop_front()
					expired.queue_free()
				fallback_body = create_actor(variant)
			fallback_body.position = at
			var fallback_turn := Heading.new()
			fallback_body.set_meta("heading_filter",fallback_turn)
			var initial_yaw: float = fallback_turn.reset(actor.facing)
			fallback_body.rotation.y = initial_yaw
			fallback_body.set_meta("target_yaw",initial_yaw)
			fallback_body.set_meta("target_position",at)
			fallback_body.set_meta("last_hp",float(actor.hp))
			fallback_body.get_child(0).reset_actor_pose()
			actors[id] = fallback_body
			created += 1
		var body: Node3D = actors[id]
		var previous: Vector3 = body.get_meta("target_position",at)
		var moving: bool = previous.distance_to(at)>0.005
		body.set_meta("target_position",at)
		var activity: Label3D = body.get_child(1)
		var resident: Dictionary = population.resident_assignments.get(id,{})
		activity.visible = labeled.has(id) and not resident.is_empty()
		if activity.visible:
			var resting: bool = actor.task=="rest"
			activity.text = ("Descansando" if p.distance_squared_to(actor.goal)<1.0 else "Volviendo al refugio") if resting else ACTIVITY.get(actor.task,DAY_DUTY.get(resident.job,"En el refugio"))
		var facing: Vector2 = actor.facing
		var turn: Heading = body.get_meta("heading_filter")
		var watching: bool = actor.task=="watch" and not moving
		body.set_meta("target_yaw",turn.observe(facing,delta,population.pending_strikes.has(id) or watching))
		if body.position.distance_to(at)>3.0: body.position = at
		var visual: Visual = body.get_child(0)
		if float(actor.hp)<float(body.get_meta("last_hp",actor.hp)): visual.react_hit()
		body.set_meta("last_hp",float(actor.hp))
		if population.attacks.has(id): visual.strike(0,Combat.WINDUP,0.40)
		var planar_speed: float = Vector2(at.x-previous.x,at.z-previous.z).length()/maxf(delta,0.001)
		visual.animate_world_actor(planar_speed if moving else 0.0,delta)
		visual.apply_animation_lod(focus.distance_squared_to(p),delta,population.attacks.has(id))

func create_actor(variant: int) -> Node3D:
	var body := Node3D.new()
	body.set_meta("variant",variant)
	add_child(body)
	var visual := Visual.new()
	body.add_child(visual)
	visual.configure_world_human(variant)
	var activity := Label3D.new()
	activity.position.y = 2.05
	activity.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	activity.font_size = 24
	activity.pixel_size = 0.006
	activity.modulate = Color("#f0e7ca")
	activity.hide()
	body.add_child(activity)
	return body

func warm_variant(variant: int) -> void:
	if actors.size()+pool.size()>=capacity: return
	for cached in pool:
		if int(cached.get_meta("variant",-1))==variant: return
	var node := create_actor(variant)
	var visual: Visual = node.get_child(0)
	visual.reset_actor_pose()
	node.hide()
	node.process_mode = Node.PROCESS_MODE_DISABLED
	visual.set_frozen(true)
	pool.append(node)

func _process(delta: float) -> void:
	var weight: float = 1.0-exp(-28.0*delta)
	for body in actors.values():
		body.position = body.position.lerp(body.get_meta("target_position",body.position),weight)
		body.rotation.y = rotate_toward(body.rotation.y,float(body.get_meta("target_yaw",body.rotation.y)),delta*5.0)
