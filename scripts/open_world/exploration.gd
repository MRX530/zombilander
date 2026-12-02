extends Node3D
## Independent experimental scene composition root; main remains the arena.
const WorldModel = preload("res://scripts/open_world/chunk_world.gd")
const Presenter = preload("res://scripts/open_world/terrain/chunk_presenter.gd")
const Explorer = preload("res://scripts/open_world/exploration_player.gd")
const ZombiePresenter = preload("res://scripts/open_world/population/zombie_presenter.gd")
const ZombieCombat = preload("res://scripts/open_world/population/zombie_combat.gd")
const SurvivorPopulation = preload("res://scripts/open_world/survivors/survivor_population.gd")
const SurvivorPresenter = preload("res://scripts/open_world/survivors/survivor_presenter.gd")
const GlobalSimulation = preload("res://scripts/open_world/simulation/global_simulation.gd")
const Survival = preload("res://scripts/open_world/survival/player_survival.gd")
const SurvivalHUD = preload("res://scripts/open_world/survival/survival_hud.gd")
const CampPresenter = preload("res://scripts/open_world/survival/camp_presenter.gd")
var survival = Survival.new()
var survival_hud: SurvivalHUD
var camp_visuals: CampPresenter
var queued_action: String = ""
var global_sim = GlobalSimulation.new()
var humans: SurvivorPopulation
var human_visuals: SurvivorPresenter
var zombies: ZombiePresenter
var health: float:
	get: return survival.needs.hp
	set(value): survival.needs.hp = clampf(value,0.0,100.0)
var noise_clock: float = 0.0
var melee_clock: float = 0.0
var aim: Vector2 = Vector2(0,1)
@export var world_seed: int = 194
var world: WorldModel
var presenter: Presenter
var player: Explorer
var camera: Camera3D
var status: Label

func _ready() -> void:
	var radius: int = 1 if OS.has_feature("mobile") else 2
	global_sim.budget = 2 if OS.has_feature("mobile") else 4
	world = WorldModel.new(world_seed,radius)
	presenter = Presenter.new()
	add_child(presenter)
	presenter.setup(world)
	var spawn = Vector2(16,16)
	presenter.sync_at(spawn,9)
	player = Explorer.new()
	player.setup()
	player.position = Vector3(spawn.x,presenter.field.height_at(spawn.x,spawn.y)+0.4,spawn.y)
	add_child(player)
	zombies = ZombiePresenter.new()
	add_child(zombies)
	zombies.setup(world,presenter)
	humans = SurvivorPopulation.new(world_seed)
	human_visuals = SurvivorPresenter.new()
	add_child(human_visuals)
	human_visuals.setup(humans,presenter)
	camp_visuals = CampPresenter.new()
	add_child(camp_visuals)
	camp_visuals.setup(presenter)
	var env_node = WorldEnvironment.new()
	var env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#68757b")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#c3c9cb")
	env.ambient_light_energy = 0.72
	env_node.environment = env
	add_child(env_node)
	var sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55,-30,0)
	sun.light_energy = 1.05
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 25.0 if OS.has_feature("mobile") else 48.0
	add_child(sun)
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 24
	add_child(camera)
	camera.current = true
	var overlay = CanvasLayer.new()
	add_child(overlay)
	status = Label.new()
	status.position = Vector2(16,16)
	overlay.add_child(status)
	survival_hud = SurvivalHUD.new()
	overlay.add_child(survival_hud)
	survival_hud.action_requested.connect(func(action: String) -> void: queued_action = action)
	update_view()

func _physics_process(delta: float) -> void:
	var local = Vector2(player.position.x,player.position.z)
	var shift: Vector2 = presenter.recenter(local)
	if shift!=Vector2.ZERO:
		player.position -= Vector3(shift.x,0,shift.y)
		local -= shift
	var pos: Vector2 = presenter.origin.to_world(local)
	var mobile: bool = OS.has_feature("mobile")
	presenter.sync_at(pos,1 if mobile else 2,2500 if mobile else 4000)
	# Do not walk into unpresented chunks while the queue catches up.
	var direction: Vector3 = player.input_direction()
	var ahead: Vector2 = pos+Vector2(direction.x,direction.z)*1.0
	if not presenter.presented.has(WorldModel.cell_at(ahead)):
		direction = Vector3.ZERO
		player.motion.reset()
	if health<=0.0:
		direction = Vector3.ZERO
		player.motion.reset()
	var sprinting: bool = Input.is_physical_key_pressed(KEY_SHIFT) and survival.needs.can_sprint()
	player.move_input(direction,sprinting,delta)
	pos = presenter.origin.to_world(Vector2(player.position.x,player.position.z))
	var context: Dictionary = zombies.simulation_context(pos if health>0.0 else Vector2.INF)
	noise_clock = maxf(0.0,noise_clock-delta)
	melee_clock = maxf(0.0,melee_clock-delta)
	if health>0.0:
		if direction.length_squared()>0.01:
			aim = Vector2(direction.x,direction.z).normalized()
			if noise_clock<=0.0:
				world.report_activity(pos,1,false)
				noise_clock = 0.8
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and melee_clock<=0.0 and not survival_hud.bag.visible and get_viewport().gui_get_hovered_control()==null:
			var mouse: Vector2 = get_viewport().get_mouse_position()
			var ray_origin: Vector3 = camera.project_ray_origin(mouse)
			var ray_dir: Vector3 = camera.project_ray_normal(mouse)
			if absf(ray_dir.y)>0.001:
				var point: Vector3 = ray_origin+ray_dir*((player.position.y-ray_origin.y)/ray_dir.y)
				var wanted: Vector2 = Vector2(point.x-player.position.x,point.z-player.position.z)
				if wanted.length_squared()>0.01: aim = wanted.normalized()
			ZombieCombat.melee(world.state,pos,aim,zombies.routes.clear_line,survival.melee_damage())
			world.report_activity(pos,1,true)
			melee_clock = 0.65
	humans.sync(world,presenter.presented)
	if queued_action!="":
		if survival.act(queued_action,pos,humans.supplies) and queued_action in ["loot","upgrade","craft_bat"]:
			world.report_activity(pos,1,false)
		queued_action = ""
	var safe: bool = humans.nearest_threat(world,pos).is_empty()
	survival.step(delta,pos,humans.supplies,direction.length_squared()>0.01,sprinting,Input.is_physical_key_pressed(KEY_T),safe)
	camp_visuals.sync(survival,humans.supplies)
	humans.step(world,presenter.presented,context,delta)
	context["humans"] = humans.targets()
	world.step(delta,context)
	for id in world.simulation.human_damage:
		humans.hurt(id,float(world.simulation.human_damage[id]))
	global_sim.step(world,humans,delta)
	human_visuals.sync_visuals(pos,delta)
	health = maxf(0.0,health-world.simulation.damage_dealt)
	zombies.sync_visuals(pos,delta,world.simulation.attacks)
	update_view()

func update_view() -> void:
	camera.position = player.position+Vector3(13,18,13)
	camera.look_at(player.position+Vector3(0,0.5,0))
	var cell: Vector2i = WorldModel.cell_at(presenter.origin.to_world(Vector2(player.position.x,player.position.z)))
	var site: String = survival.gathering.nearby(humans.supplies,presenter.origin.to_world(Vector2(player.position.x,player.position.z)))
	survival_hud.refresh(survival,site,humans.supplies.stores.get(site,{}),survival.refuge.rest_bonus(humans.supplies,presenter.origin.to_world(Vector2(player.position.x,player.position.z))))
	status.text = "Día %d %02d:00 | Vida %d | Chunk %s | Zombis %d | NPC %d | WASD / Shift / clic" % [global_sim.clock.day(),int(global_sim.clock.hour()),int(health),str(cell),world.population(),humans.active.size()] if health>0.0 else "Has muerto. Reinicia la escena con F6."

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo: return
	match event.physical_keycode:
		KEY_I: survival_hud.toggle_bag()
		KEY_E: queued_action = "loot"
		KEY_1: queued_action = "food"
		KEY_2: queued_action = "water"
		KEY_3: queued_action = "bandage"
		KEY_4: queued_action = "craft_bandage"
		KEY_5: queued_action = "craft_bat"
		KEY_R: queued_action = "upgrade"
