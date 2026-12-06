extends Node3D
## Independent experimental scene composition root; main remains the arena.
const WorldModel = preload("res://scripts/open_world/chunk_world.gd")
const Presenter = preload("res://scripts/open_world/terrain/chunk_presenter.gd")
const Explorer = preload("res://scripts/open_world/exploration_player.gd")
const ZombiePresenter = preload("res://scripts/open_world/population/zombie_presenter.gd")
const ZombieCombat = preload("res://scripts/open_world/population/zombie_combat.gd")
const SurvivorPopulation = preload("res://scripts/open_world/survivors/survivor_population.gd")
const ExpeditionPresenter = preload("res://scripts/open_world/survivors/expedition_presenter.gd")
var expeditions: ExpeditionPresenter
const SurvivorPresenter = preload("res://scripts/open_world/survivors/survivor_presenter.gd")
const GlobalSimulation = preload("res://scripts/open_world/simulation/global_simulation.gd")
const Survival = preload("res://scripts/open_world/survival/player_survival.gd")
const SurvivalHUD = preload("res://scripts/open_world/survival/survival_hud.gd")
const CampPresenter = preload("res://scripts/open_world/survival/camp_presenter.gd")
const SessionSnapshot = preload("res://scripts/open_world/persistence/session_snapshot.gd")
const SaveStore = preload("res://scripts/open_world/persistence/save_store.gd")
const Touch = preload("res://scripts/open_world/exploration_touch.gd")
const ScreenInput = preload("res://scripts/open_world/exploration_input.gd")
const Visual = preload("res://scripts/character_visual.gd")
const Ambient = preload("res://scripts/open_world/environment/ambient_world.gd")
const TropicalPilot = preload("res://scripts/open_world/terrain/tropical_pilot.gd")
const Conditions = preload("res://scripts/open_world/environment/ambient_conditions.gd")
var ambience: Ambient
const VisualFX = preload("res://scripts/open_world/environment/visual_fx.gd")
var visual_fx: VisualFX
var resource_marker: Label3D
var entrance_marker: Label3D
const InteriorTypes = preload("res://scripts/open_world/survival/interior_types.gd")
const Interior = preload("res://scripts/open_world/survival/interior_room.gd")
const InteriorEncounter = preload("res://scripts/open_world/survival/interior_encounter.gd")
var interior_encounter: InteriorEncounter
var interior: Node3D
const ExplorationSites = preload("res://scripts/open_world/generation/exploration_sites.gd")
const SiteHistory = preload("res://scripts/open_world/generation/site_history.gd")
const Architecture = preload("res://scripts/open_world/generation/building_architecture.gd")
const InteriorLevels = preload("res://scripts/open_world/survival/interior_levels.gd")
var interior_floor: int = 0
var building_levels: Array[int] = []
var floor_cache: Dictionary = {}
var interior_fade: ColorRect
var changing_interior: bool = false
var interior_tick: float = 0.0
var indoor_step_clock: float = 0.0
var interior_fog_before: bool = false
var interior_light_clock: float = 0.0
var interior_site: String = ""
var exterior_position: Vector3
# INT-C01: experimental same-world pilot. Other buildings retain the legacy path.
const ContinuousCutaway = preload("res://scripts/open_world/survival/continuous_cutaway.gd")
const CONTINUOUS_SITE = "building:-1:0:3"
const CONTINUOUS_TILE_SITE = "building:-1:0:0"
const TwoStorey = preload("res://scripts/open_world/terrain/house_two_storey_preview.gd")
var continuous_site: String = ""
var continuous_parked: Dictionary = {} # occupied, nearby homes awaiting the player
const Residency = preload("res://scripts/open_world/survival/continuous_residency.gd")
var residency = Residency.new()
@export var continuous_green_enabled: bool = true
@export var continuous_regional_enabled: bool = true
const REGIONAL_PARKED_LIMIT: int = 3
var continuous_home: Node3D
var continuous_room: Node3D
var continuous_active: bool = false
var continuous_shell: Dictionary = {}
var continuous_cutaway: Dictionary = {}
var continuous_near: Vector3 = Vector3.ZERO
const ContinuousPortal = preload("res://scripts/open_world/survival/continuous_portal.gd")
var continuous_portal: ContinuousPortal
const ContinuousVerticalAI = preload("res://scripts/open_world/survival/continuous_vertical_ai.gd")
var continuous_vertical_ai: ContinuousVerticalAI
const ContinuousStairs = preload("res://scripts/open_world/survival/continuous_stairs.gd")
# Opt-in engineering prototype; the approved single-storey exterior remains unchanged.
@export var continuous_vertical_enabled: bool = false
var continuous_stairs: ContinuousStairs
var continuous_upper: Node3D
var continuous_upper_encounter: InteriorEncounter

const TransportVisual = preload("res://scripts/open_world/survival/transport_visual.gd")
const Transport = preload("res://scripts/open_world/survival/transport.gd")
var transport_visual: TransportVisual
var driving: bool = false
var walk_shape: Shape3D
var drive_shape: BoxShape3D
const TerrainVisual = preload("res://scripts/open_world/terrain/terrain_chunk.gd")
const PhotoSurfaces = preload("res://scripts/open_world/terrain/photographic_surfaces.gd")
const SurfaceTiles = preload("res://scripts/open_world/terrain/surface_library.gd")
const StreamScenery = preload("res://scripts/open_world/terrain/scenery_assets.gd")
const StreamVehicles = preload("res://scripts/open_world/terrain/vehicle_mesh.gd")
const StreamUrban = preload("res://scripts/open_world/terrain/urban_detail.gd")
const StreamRealistic = preload("res://scripts/open_world/terrain/realistic_assets.gd")
const Wildlife = preload("res://scripts/open_world/wildlife/wildlife.gd")
var wildlife: Wildlife
const Quality = preload("res://scripts/open_world/terrain/quality_profile.gd")
const Capture = preload("res://scripts/open_world/diagnostics/performance_capture.gd")
var capture = Capture.new()
var diagnostic_travel: float = 0.0
var memory_clock: float = 0.0
var memory_pressure: bool = false
var diagnostic_chunks_start: int = 0
var diagnostic_stages_start: int = 0
var diagnostic_prediction_hits_start: int = 0
var quality = Quality.new(OS.has_feature("mobile"))
var previous_scale: float = 1.0
var previous_msaa: int = Viewport.MSAA_DISABLED
var simulation_debt: float = 0.0
const SIMULATION_INTERVAL: float = 0.05
var touch: Touch
var player_visual: Visual
var mobile_controls: bool = OS.has_feature("mobile") or "--touch-preview" in OS.get_cmdline_user_args()
var rest_requested: bool = false
var run_requested: bool = false
var hud_clock: float = 0.0
var sun: DirectionalLight3D
var environment: Environment
static var pending_session: Dictionary = {}
var save_store = SaveStore.new()
var loading: bool = false
var dead: bool = false
var preparing: bool = true
var focus_lost: bool = false
var application_paused: bool = false
const WorldMap = preload("res://scripts/open_world/survival/world_map.gd")
var world_map: WorldMap
var current_zone: int = -1
const ChunkClearance = preload("res://scripts/open_world/streaming/chunk_clearance.gd")
const LoadingOverlay = preload("res://scripts/open_world/streaming/loading_overlay.gd")
var loading_overlay: LoadingOverlay
const DeathScreen = preload("res://scripts/open_world/survival/death_screen.gd")
var death_screen: DeathScreen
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
var horn_cooldown: float = 0.0
var movement_noise: String = ""
const PlayerMelee = preload("res://scripts/open_world/population/player_melee.gd")
var melee = PlayerMelee.new()
var desktop_fire_held: bool = false
var desktop_fire_buffer: float = 0.0
var desktop_click_aim: Vector2 = Vector2.ZERO
const FIRE_BUFFER_SECONDS: float = 0.20
var aim: Vector2 = Vector2(0,1)
@export var world_seed: int = 194
var world: WorldModel
var presenter: Presenter
var player: Explorer
const CameraVisibility = preload("res://scripts/open_world/environment/camera_visibility.gd")
var camera_visibility := CameraVisibility.new()
var exterior_zoom: float = 18.5
var camera: Camera3D
const EXTERIOR_CAMERA_SIZE: float = 18.5
var status: Label

func _ready() -> void:
	previous_scale = get_viewport().scaling_3d_scale
	previous_msaa = get_viewport().msaa_3d
	var graphical: bool = DisplayServer.get_name()!="headless"
	if graphical:
		loading_overlay = LoadingOverlay.new()
		add_child(loading_overlay)
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
	var radius: int = 1 if OS.has_feature("mobile") else 2
	global_sim.budget = 2 if OS.has_feature("mobile") else 4
	var restored: Dictionary = pending_session
	pending_session = {}
	var spawn = Vector2(16,16)
	if restored.is_empty():
		world = WorldModel.new(world_seed,radius,WorldModel.Profile.DEFAULT_SIZE,WorldModel.Profile.TOWN_ID)
		humans = SurvivorPopulation.new(world_seed,world.profile)
	else:
		world = restored.world
		world_seed = world.world_seed
		humans = restored.humans
		global_sim = restored.simulation
		global_sim.budget = 2 if OS.has_feature("mobile") else 4
		survival = restored.survival
		residency.sleeping = restored.get("continuous_residency",{})
		if not residency.sleeping.is_empty(): continuous_green_enabled = true
		spawn = restored.position
	presenter = Presenter.new()
	add_child(presenter)
	presenter.setup(world)
	presenter.recenter(spawn)
	var expected: int = world.expected_chunks(spawn)
	if graphical:
		while presenter.presented.size()<expected:
			presenter.sync_at(spawn,1)
			loading_overlay.update_progress("Generando terreno %d/%d" % [presenter.presented.size(),expected],65.0*presenter.presented.size()/expected)
			await get_tree().process_frame
	else:
		# Keep headless scene integration tests synchronous.
		presenter.sync_at(spawn,expected)
	player = Explorer.new()
	player.setup()
	var local_spawn: Vector2 = presenter.origin.to_local(spawn)
	player.position = Vector3(local_spawn.x,presenter.surface_height_at(spawn)+0.4,local_spawn.y)
	add_child(player)
	walk_shape = player.get_child(0).shape
	drive_shape = BoxShape3D.new()
	drive_shape.size = Transport.SIZE
	transport_visual = TransportVisual.new()
	add_child(transport_visual)
	var listener = AudioListener3D.new()
	player.add_child(listener)
	listener.position.y = 1.4
	listener.make_current()
	ambience = Ambient.new()
	add_child(ambience)
	ambience.setup(world_seed,OS.has_feature("mobile"))
	visual_fx = VisualFX.new()
	add_child(visual_fx)
	visual_fx.setup()
	resource_marker = Label3D.new()
	resource_marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	resource_marker.pixel_size = 0.008
	resource_marker.font_size = 26
	resource_marker.modulate = Color("#e8d5ab")
	resource_marker.hide()
	add_child(resource_marker)
	entrance_marker = Label3D.new()
	entrance_marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	entrance_marker.font_size = 34
	entrance_marker.pixel_size = 0.006
	entrance_marker.modulate = Color("#e6d7ad")
	entrance_marker.hide()
	add_child(entrance_marker)
	# Keep the physical capsule; replace its provisional visual only.
	var capsule_visual = player.get_child(1) as Node3D
	if capsule_visual!=null: capsule_visual.hide()
	player_visual = Visual.new()
	player.add_child(player_visual)
	player_visual.configure(false,0,false,true)
	player_visual.calibrate_explorer_gait()
	player_visual.set_illustrated_player(true)
	if int(survival.weapon_profile().kind)!=0: player_visual.set_weapon(int(survival.weapon_profile().kind))
	zombies = ZombiePresenter.new()
	add_child(zombies)
	zombies.setup(world,presenter)
	wildlife = Wildlife.new()
	add_child(wildlife)
	wildlife.setup(world_seed)
	wildlife.dead_ids = restored.get("wildlife_dead",{}).duplicate()
	zombies.update_obstacles()
	wildlife.sync(presenter,zombies.routes)
	human_visuals = SurvivorPresenter.new()
	add_child(human_visuals)
	human_visuals.setup(humans,presenter)
	expeditions = ExpeditionPresenter.new()
	add_child(expeditions)
	camp_visuals = CampPresenter.new()
	add_child(camp_visuals)
	camp_visuals.setup(presenter)
	var env_node = WorldEnvironment.new()
	var env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#68757b")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#c3c9cb")
	env.ambient_light_energy = 0.48
	# Compatibility-safe color adjustment, not a costly screen-space effect.
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.0
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 0.82
	env.fog_enabled = true
	env.fog_density = 0.003
	env.fog_light_color = Color("#91a7b5")
	env_node.environment = env
	add_child(env_node)
	environment = env
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48,-38,0)
	sun.light_energy = 1.05
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 25.0 if OS.has_feature("mobile") else 48.0
	add_child(sun)
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = EXTERIOR_CAMERA_SIZE
	add_child(camera)
	camera.current = true
	var overlay = CanvasLayer.new()
	add_child(overlay)
	status = Label.new()
	status.position = Vector2(16,16)
	overlay.add_child(status)
	var transition_layer := CanvasLayer.new()
	transition_layer.layer = 10
	add_child(transition_layer)
	interior_fade = ColorRect.new()
	interior_fade.color = Color(0,0,0,0)
	interior_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	transition_layer.add_child(interior_fade)
	interior_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	survival_hud = SurvivalHUD.new()
	survival_hud.mobile_mode = mobile_controls
	survival_hud.quality_requested.connect(select_quality)
	survival_hud.diagnostic_requested.connect(start_diagnostic)
	overlay.add_child(survival_hud)
	survival_hud.attach_status(status)
	if world.profile!=null:
		world_map = WorldMap.new()
		world_map.world = world
		world_map.hide()
		world_map.mouse_filter = Control.MOUSE_FILTER_STOP
		overlay.add_child(world_map)
		world_map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		update_zone(spawn)
	touch = Touch.new()
	overlay.add_child(touch)
	touch.set_active(false)
	touch.action_requested.connect(func(action: String) -> void: queued_action = action)
	survival_hud.action_requested.connect(func(action: String) -> void: queued_action = action)
	survival_hud.bag.visibility_changed.connect(_on_bag_visibility)
	humans.sync(world,presenter.presented)
	if not restored.is_empty(): survival.announce("Partida recuperada" if restored.get("recovered",false) else "Partida cargada")
	death_screen = DeathScreen.new()
	add_child(death_screen)
	death_screen.action_requested.connect(on_death_action)
	apply_quality()
	update_view()
	if graphical:
		loading_overlay.update_progress("Preparando personajes",78.0)
		var no_attacks: Array[String] = []
		for i in range(maxi(ceili(float(zombies.capacity)/2.0),maxi(human_visuals.capacity,6))):
			zombies.sync_visuals(spawn,0.0,no_attacks)
			human_visuals.sync_visuals(spawn,0.0)
			wildlife.prepare_visuals(spawn,presenter)
			await get_tree().process_frame
		# Allow a spare rig for each model encountered away from spawn. Each
		# is constructed behind the loading overlay and within the existing pool cap.
		if not OS.has_feature("mobile"):
			loading_overlay.update_progress("Preparando variantes de personajes",90.0)
			for variant in range(4):
				zombies.warm_variant(variant)
				await get_tree().process_frame
				human_visuals.warm_variant(variant)
				await get_tree().process_frame
		loading_overlay.update_progress("Preparando recursos del mapa",91.0)
	await warm_stream_assets(graphical)
	if graphical:
		loading_overlay.update_progress("Preparando renderizado",94.0)
		# The opaque overlay covers the camera, but the 3D viewport still renders.
		await RenderingServer.frame_post_draw
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		loading_overlay.update_progress("Listo",100.0)
		loading_overlay.queue_free()
		loading_overlay = null
	presenter.enable_prediction(graphical)
	global_sim.threaded_seeding = graphical
	preparing = false
	touch.set_active(mobile_controls and health>0.0)
	if health<=0.0: enter_death()

## Warm only the existing shared exterior library, before accepting movement.
## Headless integration uses the same warmup; graphical loads yield for UI.
func warm_stream_assets(graphical: bool) -> void:
	for kind in ["brick","plaster_worn","wood_planks","metal"]:
		for map_name in PhotoSurfaces.MAPS:
			PhotoSurfaces.architecture_texture(kind,map_name)
			if graphical: await get_tree().process_frame
	for kind in StreamScenery.PATHS:
		StreamScenery.mesh_for(kind)
		if graphical: await get_tree().process_frame
	# Only create the CPU-generated fallbacks if the corresponding source is absent.
	if StreamScenery.mesh_for("roof")==null:
		SurfaceTiles.tile("roof")
		if graphical: await get_tree().process_frame
	for pair in [["plaster_worn","plaster"],["wood_planks","wood"]]:
		if PhotoSurfaces.architecture_texture(pair[0],"albedo")==null:
			SurfaceTiles.tile(pair[1])
			if graphical: await get_tree().process_frame
	if not OS.has_feature("mobile"):
		for kind in StreamVehicles.SIZES:
			for variant in range(4):
				StreamVehicles.model(kind,variant)
				if graphical: await get_tree().process_frame
		for kind in ["dumpster","barrel","sign","pole"]:
			StreamUrban.model(kind)
			if graphical: await get_tree().process_frame
		var anchor := Node3D.new()
		anchor.hide()
		add_child(anchor)
		for kind in ["covered_car","street_lamp_01","metal_trash_can"]:
			var model: Node3D = StreamRealistic.fit(anchor,kind,Vector3.ONE)
			if model!=null: model.free()
			if graphical: await get_tree().process_frame
		anchor.free()

func _exit_tree() -> void:
	global_sim.stop_preparation()
	for context in continuous_parked.values(): context.portal.clear_bindings()
	continuous_parked.clear()
	if continuous_portal!=null:
		continuous_portal.clear_bindings()
		continuous_portal = null
	# Inactive floors are detached Nodes, not RefCounted resources. The scene
	# tree only destroys attached children; explicitly dispose of cached floors
	# on quit/reload, without mutating the abandoned world or its saved stock.
	for entry in floor_cache.values():
		var room: Node3D = entry.room
		if is_instance_valid(room) and room.get_parent()==null: room.free()
	floor_cache.clear()
	interior_encounter = null
	interior = null
	var view: Viewport = get_viewport()
	if is_instance_valid(view):
		view.scaling_3d_scale = previous_scale
		view.msaa_3d = previous_msaa as Viewport.MSAA

func select_quality(value: int) -> void:
	if value<0:
		quality.automatic = true
		quality.reset_samples()
	else:
		quality.choose(value)
	apply_quality()

func apply_quality() -> void:
	presenter.set_quality(quality.level,quality.automatic and not OS.has_feature("mobile"))
	TerrainVisual.update_surface_parameter("surface_relief",quality.level>Quality.Level.LOW)
	ambience.set_quality(quality.particle_fraction())
	visual_fx.set_quality(quality.particle_fraction())
	var mobile: bool = OS.has_feature("mobile")
	get_viewport().scaling_3d_scale = quality.render_scale(mobile)
	get_viewport().msaa_3d = Viewport.MSAA_2X if quality.level==Quality.Level.HIGH else Viewport.MSAA_DISABLED
	player_visual.set_illustrated_player(presenter.geometry_quality>Quality.Level.LOW)
	sun.shadow_enabled = quality.level>Quality.Level.LOW
	sun.directional_shadow_max_distance = quality.shadow_distance(mobile)
	# Two cascades retain directional shadows with lower measured render cost.
	# Keep a project-setting override for visual or hardware comparison.
	Conditions.configure_shadows(sun,quality.level==Quality.Level.HIGH and bool(ProjectSettings.get_setting("zombilander/rendering/four_shadow_cascades",false)))
	if is_instance_valid(interior): interior.atmosphere.set_quality(quality.level)
	survival_hud.set_quality_status(quality.level,quality.automatic)

func _process(delta: float) -> void:
	if dead or preparing or loading or focus_lost or application_paused: return
	if DisplayServer.get_name()=="headless" or not is_instance_valid(survival_hud): return
	if quality.sample(delta): apply_quality()
	memory_clock += delta
	if memory_clock>=2.0:
		memory_clock = 0.0
		maintain_memory()
	if not is_instance_valid(interior):
		var focus: Vector2 = presenter.origin.to_world(Vector2(player.position.x,player.position.z))
		expeditions.sync(global_sim.expeditions,presenter,focus,global_sim.clock.debt,delta)
	if capture.active: sample_diagnostic()

func maintain_memory() -> void:
	if not OS.has_feature("mobile"): return
	var mb: float = Performance.get_monitor(Performance.MEMORY_STATIC)/1048576.0
	# Internal soft policy, not a device memory limit; hysteresis prevents churn.
	if mb>550.0: memory_pressure = true
	elif mb<450.0: memory_pressure = false
	presenter.cache.capacity = 1 if memory_pressure else 4
	presenter.cache.trim(presenter.cache.capacity)
	if memory_pressure:
		for pool in [zombies.pool,human_visuals.pool,wildlife.pool]:
			while pool.size()>1:
				var node: Node3D = pool.pop_front()
				node.queue_free()

func start_diagnostic() -> void:
	if capture.active: return
	diagnostic_travel = 0.0
	diagnostic_chunks_start = presenter.queue.total_built
	diagnostic_stages_start = presenter.completed_stages
	diagnostic_prediction_hits_start = presenter.prediction.hits
	presenter.queue.peak_usec = 0
	presenter.stage_peak_usec = 0
	var view: Viewport = get_viewport()
	capture.begin({"os":OS.get_name(),"engine":Engine.get_version_info().get("string",""),"renderer":RenderingServer.get_current_rendering_method(),"gpu":RenderingServer.get_video_adapter_name(),"viewport":[view.get_visible_rect().size.x,view.get_visible_rect().size.y],"mobile_feature":OS.has_feature("mobile"),"quality_initial":quality.level,"automatic_quality":quality.automatic,"build":"GFX12b-windows-stability","world_seed":world_seed,"start_world":[presenter.origin.to_world(Vector2(player.position.x,player.position.z)).x,presenter.origin.to_world(Vector2(player.position.x,player.position.z)).y],"ai_profile":"nested timings; do not add to parent totals"})
	survival_hud.diagnostic_started()

func sample_diagnostic() -> void:
	var now: int = Time.get_ticks_usec()
	capture.frame(now)
	if capture.due(now):
		var view: Viewport = get_viewport()
		var zombie_count: int = 0
		for cell in world.active: zombie_count += world.active[cell].zombies.size()
		capture.add_sample(now,{
			"fps":Engine.get_frames_per_second(),
			"engine_process_ms":Performance.get_monitor(Performance.TIME_PROCESS)*1000.0,
			"engine_physics_ms":Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)*1000.0,
			"draw_calls":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			"primitives":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
			"render_objects":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME),
			"nodes":get_tree().get_node_count(),
			"static_memory_mb":snappedf(Performance.get_monitor(Performance.MEMORY_STATIC)/1048576.0,0.1),
			"video_memory_mb":snappedf(float(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED))/1048576.0,0.1),
			"ai_scheduler":humans.scheduler.stats(),
			"ai_cooperation":humans.cooperation.stats(),
			"ai_jobs":humans.jobs.stats(),
			"ai_collective":humans.strategy.stats(),
			"ai_wildlife":wildlife.behavior_stats(),
			"ai_navigation":zombies.routes.route_stats(),
			"travel_m":snappedf(diagnostic_travel,0.01),"new_chunks":presenter.queue.total_built-diagnostic_chunks_start,"new_stages":presenter.completed_stages-diagnostic_stages_start,"prediction_hits_in_capture":presenter.prediction.hits-diagnostic_prediction_hits_start,
			"stage_peak_ms":presenter.stage_peak_usec/1000.0,"stage_peak_phase":presenter.stage_peak_phase,"stage_peak_cell":str(presenter.stage_peak_cell),"stages_completed":presenter.completed_stages,"chunks_pending":presenter.queue.pending.size(),
			"prediction_hits":presenter.prediction.hits,"prediction_ready":presenter.prediction.ready.size(),"prediction_jobs":presenter.prediction.completed,
			"memory_pressure":memory_pressure,"cached_chunks":presenter.cache.entries.size(),"cache_capacity":presenter.cache.capacity,
			"pooled_zombies":zombies.pool.size(),"pooled_survivors":human_visuals.pool.size(),"pooled_animals":wildlife.pool.size(),
			"animals":wildlife.animals.size(),"animal_models":wildlife.visuals.size(),
			"remote_known":world.state.known_cells.size(),"remote_seed_pending":maxi(0,GlobalSimulation.due_seeds(global_sim.clock.seconds)-global_sim.seed_cursor),"remote_seed_commits":global_sim.seed_commits,"remote_seed_commit_peak_ms":float(global_sim.seed_commit_peak_usec)/1000.0,"remote_processed":global_sim.remote.processed,"remote_sampled_backlog_s":global_sim.remote.last_backlog,
			"chunks":presenter.presented.size(),"chunks_built":presenter.queue.total_built,"chunk_peak_ms":presenter.queue.peak_usec/1000.0,
			"zombies":zombie_count,"survivors":humans.active.size(),"zombie_models":zombies.actors.size(),"survivor_models":human_visuals.actors.size(),
			"quality":quality.level,"scale_3d":view.scaling_3d_scale,"shadows":sun.shadow_enabled,
			"visibility":presenter.visibility_stats(presenter.origin.to_world(Vector2(player.position.x,player.position.z))),
			"moving":touch.move_axis.length()>0.12 if mobile_controls else player.input_axis().length()>0.12,
			"bag_open":survival_hud.bag.visible
		})
		survival_hud.diagnostic_progress(capture.remaining(now))
	if capture.remaining(now)<=0:
		survival_hud.diagnostic_finished(capture.finish())

func _physics_process(delta: float) -> void:
	if dead or loading or preparing or changing_interior or focus_lost or application_paused: return
	if health<=0.0:
		enter_death()
		return
	if is_instance_valid(interior):
		step_interior(delta)
		return
	var profile_total: int = capture.stamp()
	var profile_mark: int = profile_total
	var local = Vector2(player.position.x,player.position.z)
	var shift: Vector2 = presenter.recenter(local)
	if shift!=Vector2.ZERO:
		player.position -= Vector3(shift.x,0,shift.y)
		camera.position -= Vector3(shift.x,0,shift.y)
		visual_fx.recenter(shift)
		zombies.recenter_deaths(shift)
		local -= shift
	var pos: Vector2 = presenter.origin.to_world(local)
	var mobile: bool = OS.has_feature("mobile")
	# Protect the full orthographic view, even on wide Windows monitors.
	var viewport_size: Vector2 = get_viewport().get_visible_rect().size
	presenter.configure_view(EXTERIOR_CAMERA_SIZE,viewport_size.x/maxf(1.0,viewport_size.y))
	evict_distant_continuous(pos)
	presenter.sync_at(pos,1 if mobile else 2,quality.build_usec(mobile))
	profile_mark = capture.mark("streaming",profile_mark)
	# Do not walk into unpresented chunks while the queue catches up.
	var modal: bool = combat_modal_open()
	touch.set_active(mobile_controls and not modal and health>0.0)
	var axis: Vector2 = touch.move_axis if mobile_controls else player.input_axis()
	var direction: Vector3 = ScreenInput.world_direction(camera,axis)
	if modal:
		direction = Vector3.ZERO
		player.motion.reset()
	presenter.predict(pos,Vector2(direction.x,direction.z),driving)
	prepare_continuous_house(pos)
	if health<=0.0:
		direction = Vector3.ZERO
		player.motion.reset()
	direction *= survival.movement_factor()
	if melee.active(): direction *= 0.45
	if driving:
		# A vehicle needs clearance for its entire body before changing heading.
		if direction.length_squared()>0.01:
			var heading: float = atan2(-direction.x,-direction.z)
			if vehicle_clear(player.position,heading) and footprint_loaded(pos,heading,Transport.SIZE):
				player.rotation.y = heading
			else:
				direction = Vector3.ZERO
				player.motion.reset()
		if survival.transport.speed_factor()<=0.0:
			direction = Vector3.ZERO
			player.motion.reset()
	if driving and survival_hud.bag.visible: player.motion.reset()
	var sprinting: bool = not driving and not melee.active() and direction.length_squared()>0.01 and (touch.run_held if mobile_controls else Input.is_physical_key_pressed(KEY_SHIFT)) and survival.needs.can_sprint() and not survival_hud.bag.visible
	var before_move: Vector3 = player.position
	player.move_input(direction,sprinting,delta,survival.transport.speed_factor() if driving else 1.0,driving,stream_speed_limit.bind(pos))
	if not driving and continuous_crossed_inside():
		activate_continuous_house()
		return
	if continuous_portal!=null or not continuous_parked.is_empty():
		var portal_damage: float = step_continuous_portal(delta)
		if portal_damage>0.0: survival.needs.zombie_wound(portal_damage)
	var travel: float = Vector2(player.position.x-before_move.x,player.position.z-before_move.z).length()
	if capture.active: diagnostic_travel += travel
	var actual_speed: float = travel/maxf(delta,0.0001)
	if driving:
		survival.transport.travel(travel,direction.length_squared()>0.01 and player.get_slide_collision_count()>0 and travel<0.001)
	pos = presenter.origin.to_world(Vector2(player.position.x,player.position.z))
	if driving:
		survival.transport.parked = pos
		survival.transport.yaw = player.rotation.y
	sync_transport()
	update_zone(pos)
	CameraVisibility.follow(camera,player.position,Vector3(13,15.5,13),delta)
	camera.size = lerpf(camera.size,exterior_zoom,1.0-exp(-delta*9.0))
	var visibility_mark: int = capture.stamp()
	camera_visibility.step(camera,player.position,presenter.presented,delta)
	capture.mark("presentation.camera_visibility",visibility_mark)
	var context: Dictionary = zombies.simulation_context(pos if health>0.0 else Vector2.INF)
	horn_cooldown = maxf(0.0,horn_cooldown-delta)
	update_movement_noise(pos,delta,actual_speed,sprinting)
	# Cancel before advancing the contact clock when a modal blocks combat.
	if modal:
		_clear_attack_input()
	elif driving:
		# Preserve the steering stick while rejecting combat in a vehicle.
		desktop_fire_buffer = 0.0
		touch.consume_fire()
		if melee.active():
			melee.cancel()
			player_visual.cancel_strike()
	var contact: bool = melee.advance(delta)
	if health>0.0:
		if direction.length_squared()>0.01:
			aim = Vector2(direction.x,direction.z).normalized()
		var aim_axis: Vector2 = touch.aim_axis if touch.aim_axis.length()>0.12 else touch.remembered_aim
		var touch_aim: Vector3 = ScreenInput.world_direction(camera,aim_axis)
		if mobile_controls and touch_aim.length_squared()>0.01: aim = Vector2(touch_aim.x,touch_aim.z).normalized()
		var pointer_clear: bool = get_viewport().gui_get_hovered_control()==null and get_viewport().get_visible_rect().has_point(get_viewport().get_mouse_position())
		if not mobile_controls and not melee.active() and pointer_clear:
			var wanted: Vector3 = ScreenInput.pointer_direction(camera,get_viewport().get_mouse_position(),player.position)
			if wanted.length_squared()>0.01: aim = Vector2(wanted.x,wanted.z)
		var attack_requested: bool = not modal and not driving and (touch.wants_fire() if mobile_controls else (desktop_fire_buffer>0.0 or (desktop_fire_held and pointer_clear and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT))))
		if melee.active() or contact: aim = melee.direction
		if contact and not modal:
			resolve_melee(pos)
		if attack_requested and not melee.active() and not contact and not survival_hud.bag.visible:
			if not mobile_controls:
				if desktop_fire_buffer>0.0 and desktop_click_aim.length_squared()>0.01: aim = desktop_click_aim
				else:
					var wanted: Vector3 = ScreenInput.pointer_direction(camera,get_viewport().get_mouse_position(),player.position)
					if wanted.length_squared()>0.01: aim = Vector2(wanted.x,wanted.z)
			if melee.begin(aim,survival.melee_damage(),survival.weapon_profile()):
				desktop_fire_buffer = 0.0
				touch.consume_fire()
				player_visual.strike(melee.style,melee.windup,melee.duration-melee.windup)
				ambience.play_effect("swing")
				world.noise.report_player(pos,"melee")
				aim = melee.direction
	touch.advance(delta)
	desktop_fire_buffer = maxf(0.0,desktop_fire_buffer-delta)
	profile_mark = capture.mark("player_input_combat",profile_mark)
	humans.sync(world,presenter.presented)
	if queued_action!="":
		var action: String = queued_action
		queued_action = ""
		if action=="menu":
			loading = true
			_clear_attack_input()
			call_deferred("return_to_menu")
			return
		elif action=="run":
			run_requested = not run_requested
		elif action=="rest":
			rest_requested = not rest_requested
		elif action=="save":
			save_game(pos)
		elif action=="load":
			load_game()
			if loading: return
		elif action=="restore_vehicle":
			var site: String = survival.gathering.nearby(humans.supplies,pos)
			var proposed: Vector3 = player.position+Vector3(4.0,0,0)
			var point: Vector2 = presenter.origin.to_world(Vector2(proposed.x,proposed.z))
			proposed.y = presenter.surface_height_at(point)+0.10
			if survival.campsystems.built(site,"workbench") and footprint_loaded(point,0.0,Transport.SIZE) and vehicle_clear(proposed,0.0) and survival.transport.restore_vehicle(survival.inventory,point):
				survival.announce("Vehículo restaurado. Abastécelo y conduce.")
			else: survival.announce("Necesitas banco, espacio y 10 chatarra, 2 madera, 2 tela")
		elif action=="horn":
			if driving and survival.transport.speed_factor()>0.0 and horn_cooldown<=0.0:
				horn_cooldown = 2.6
				world.noise.report_player(pos,"horn")
				ambience.play_effect("horn")
			elif not driving: survival.announce("El claxon se usa desde el vehículo")
		elif action in ["drive_vehicle","refuel_vehicle","repair_vehicle"]:
			vehicle_action(action,pos)
		elif action in ["door_toggle","door_force","door_bar"]:
			operate_door(humans.supplies.entry_nearby(pos),action,false)
		elif action=="enter_building" or ((action=="loot" or action.begins_with("loot_")) and not driving and not humans.supplies.entry_nearby(pos).is_empty()):
			transition_interior(true,pos)
			return
		elif action=="tame_chicken":
			var site: String = survival.gathering.nearby(humans.supplies,pos)
			if survival.refuge.camps.has(site) and survival.campsystems.built(site,"coop") and survival.campsystems.records[site].chickens<3 and survival.inventory.count("food")>0:
				var caught: String = wildlife.catch_chicken(pos,zombies.routes.clear_line)
				if caught!="":
					survival.inventory.remove("food")
					survival.campsystems.accept_chicken(site)
					survival.announce("Gallina domesticada en el gallinero")
				else: survival.announce("Acércate a una gallina")
			else: survival.announce("Necesitas gallinero y comida")
		elif action=="loot":
			var record: Dictionary = survival.nature.nearby(presenter,pos,zombies.routes.clear_line)
			var site: String = survival.gathering.nearby(humans.supplies,pos)
			if not record.is_empty() and (record.kind=="carcass" or site==""):
				if survival.nature.collect(survival.inventory,record):
					survival.gain("gathering",1)
					survival.announce("Recogido: "+str({"raw_meat":"carne cruda","wood":"madera","herbs":"hierbas"}[record.item]))
					ambience.play_effect("pickup")
					world.noise.report_player(pos,"loot")
				else: survival.announce("Mochila llena o recurso agotado")
			elif site!="": survival.announce("Busca la puerta para registrar el interior")
		elif action.begins_with("loot_"):
			survival.announce("Entra al edificio para registrar un contenedor")
		elif survival.act(action,pos,humans.supplies):
			if action in ["loot","upgrade","craft_bat","craft_axe","craft_spear"]:
				world.noise.report_player(pos,"loot" if action=="loot" else "build")
				if action=="loot": ambience.play_effect("pickup")
			if action.begins_with("equip_") or action in ["craft_bat","craft_axe","craft_spear"]:
				melee.cancel()
				player_visual.cancel_strike()
				var kind: int = survival.weapon_profile().kind
				if player_visual.weapon_kind!=kind: player_visual.set_weapon(kind)
	survival.needs.hurt(global_sim.incidents.heat(pos)*delta)
	var wants_rest: bool = not modal and (rest_requested if mobile_controls else Input.is_physical_key_pressed(KEY_T))
	# Safety only affects the existing rest action. Do not search for threats
	# at player physics rate during ordinary walking or combat.
	var safe: bool = not wants_rest or humans.nearest_threat(world,pos).is_empty()
	survival.step(delta,pos,humans.supplies,actual_speed>0.10 and not driving,sprinting and actual_speed>0.10,wants_rest,safe,Conditions.weather_at(world_seed,global_sim.clock.seconds),global_sim.clock.hour())
	if health<=0.0:
		enter_death()
		return
	profile_mark = capture.mark("survival_and_actions",profile_mark)
	# AI and navigation run at 20 Hz. Player movement/input retain physics rate.
	simulation_debt += delta
	if simulation_debt>=SIMULATION_INTERVAL:
		var dt: float = minf(simulation_debt,0.15)
		simulation_debt -= dt
		camp_visuals.sync(survival,humans.supplies,global_sim.clock.hour())
		profile_mark = capture.mark("camp_visuals",profile_mark)
		context["distance_lod"] = true
		context["focus"] = pos
		context["hour"] = global_sim.clock.hour()
		zombies.routes.begin_tick()
		context["advanced_steer"] = continuous_steer if continuous_portal!=null or not continuous_parked.is_empty() else zombies.routes.advance
		if continuous_portal!=null or not continuous_parked.is_empty(): context["steer"] = continuous_steer
		context["collective_ai"] = true
		context["functional_jobs"] = true
		context["cooperative_ai"] = true
		context["tactical_combat"] = true
		context["utility_decisions"] = true
		context["human_perception"] = true
		context["stagger_decisions"] = true
		context["ai_capture"] = capture
		context["interior_reserved"] = reserved_on_floors(false)
		context["interior_humans"] = reserved_on_floors(true)
		humans.step(world,presenter.presented,context,dt)
		profile_mark = capture.mark("survivor_ai",profile_mark)
		wildlife.advanced = true
		wildlife.step(dt,world,presenter,zombies.routes,pos,ambience,humans.active,global_sim.clock.hour())
		profile_mark = capture.mark("wildlife_ai",profile_mark)
		var targets: Array[Dictionary] = humans.targets(reserved_on_floors(true))
		targets.append_array(wildlife.targets())
		context["humans"] = targets
		context["distance_lod"] = true
		context["focus"] = pos
		world.step(dt,context)
		for id in world.simulation.human_damage:
			if wildlife.animals.has(id): wildlife.hurt(id,float(world.simulation.human_damage[id]))
			else: humans.hurt(id,float(world.simulation.human_damage[id]))
		profile_mark = capture.mark("zombie_ai",profile_mark)
		global_sim.step(world,humans,dt,survival.refuge.camps)
		profile_mark = capture.mark("remote_simulation",profile_mark)
		survival.interiors.occupation.step(humans,survival.interiors,dt,"",reserved_on_floors(true))
		profile_mark = capture.mark("interior_occupation",profile_mark)
		var presentation_mark: int = profile_mark
		human_visuals.sync_visuals(pos,dt,reserved_on_floors(true))
		presentation_mark = capture.mark("presentation.survivors",presentation_mark)
		if world.simulation.damage_dealt>0.0:
			# Interrupt the committed attack on injury, matching horde combat.
			melee.cancel()
			player_visual.cancel_strike()
			ambience.play_effect("hurt")
			player_visual.react_hit()
			survival.needs.zombie_wound(world.simulation.damage_dealt)
		if health<=0.0:
			enter_death()
			return
		presentation_mark = capture.mark("presentation.player_reaction",presentation_mark)
		ambience.play_encounters(world,humans,presenter,pos)
		presentation_mark = capture.mark("presentation.encounter_audio",presentation_mark)
		zombies.sync_visuals(pos,dt,world.simulation.attacks,reserved_on_floors(false))
		presentation_mark = capture.mark("presentation.infected",presentation_mark)
		visual_fx.refresh_contacts(player,zombies.actors,human_visuals.actors,wildlife.visuals,presenter)
		capture.mark("presentation.contact_shadows",presentation_mark)
		profile_mark = capture.mark("npc_models_animation_audio",profile_mark)
	ambience.step(delta,player.position,pos,presenter,global_sim.clock.hour(),global_sim.clock.seconds,0.0 if driving else travel,sprinting)
	visual_fx.update_player_contact(player,presenter,not driving)
	visual_fx.step(delta)
	profile_mark = capture.mark("ambient_effects",profile_mark)
	# Face the actual travel vector while moving; mouse aim remains independent
	# until a strike commits. This eliminates sideways running toward the cursor.
	if not driving:
		var displacement = Vector2(player.position.x-before_move.x,player.position.z-before_move.z)
		player.face_motion(displacement/maxf(delta,0.0001),aim,melee.active() or contact,delta)
		player_visual.animate_explorer(actual_speed if health>0.0 else 0.0,sprinting,delta,melee.elapsed if melee.active() else -1.0)
	hud_clock += delta
	update_view(false)
	capture.mark("player_animation_hud",profile_mark)
	capture.mark("total_script_physics",profile_total)

func update_movement_noise(at: Vector2,delta: float,speed: float,sprinting: bool,indoors: bool = false) -> void:
	var kind := ""
	if driving and survival.transport.speed_factor()>0.0:
		kind = "engine" if speed>0.30 else "engine_idle"
	elif speed>0.25 and player.is_on_floor():
		kind = "inside" if indoors else ("run" if sprinting else "step")
	noise_clock = maxf(0.0,noise_clock-delta)
	if kind!=movement_noise:
		movement_noise = kind
		noise_clock = 0.0
	if kind=="" or noise_clock>0.0: return
	world.noise.report_player(at,kind)
	noise_clock = 0.75 if driving else (0.42 if sprinting else 0.64)

func update_zone(at: Vector2) -> void:
	if world_map==null: return
	var zone := world.profile.zone_index(at)
	if current_zone!=zone:
		current_zone = zone
		world.discovered[zone] = true
		var definition = world.profile.zones[zone]
		survival_hud.zone_status.text = "%s · Peligro %d/5" % [definition.label,definition.danger]
		survival_hud.zone_status.show()
	if not at.is_equal_approx(world_map.position_world):
		world_map.position_world = at
		if world_map.visible: world_map.queue_redraw()

func stream_speed_limit(planar: Vector3,delta: float,pos: Vector2) -> float:
	var heading := Vector2(planar.x,planar.z)
	var reach := maxf(2.0,heading.length()*0.65)
	if heading.is_zero_approx():
		survival_hud.streaming_status.hide()
		return 1.0
	var half := Vector2(0.32,0.32)
	if driving:
		var yaw := player.rotation.y
		var c := absf(cos(yaw))
		var s := absf(sin(yaw))
		half = Vector2(c*Transport.SIZE.x+s*Transport.SIZE.z,s*Transport.SIZE.x+c*Transport.SIZE.z)*0.5
	var clear := ChunkClearance.distance(presenter.presented,pos,heading.normalized(),reach,half,world.profile.bounds if world.profile!=null else Rect2i())
	survival_hud.streaming_status.visible = clear<reach
	return minf(clear/reach,clear/maxf(0.001,heading.length()*delta))

func footprint_loaded(at: Vector2,heading: float,size: Vector3) -> bool:
	var vehicle_basis = Basis(Vector3.UP,heading)
	var half: Vector3 = size*0.5
	for x in [-half.x,half.x]:
		for z in [-half.z,half.z]:
			var corner: Vector3 = vehicle_basis*Vector3(x,0,z)
			var cell := WorldModel.cell_at(at+Vector2(corner.x,corner.z))
			if world.permits(cell) and not presenter.presented.has(cell): return false
	return presenter.presented.has(WorldModel.cell_at(at))

func vehicle_clear(at: Vector3,heading: float,shape: Shape3D = null) -> bool:
	var query = PhysicsShapeQueryParameters3D.new()
	query.shape = drive_shape if shape==null else shape
	var center_y: float = Transport.COLLIDER_Y if shape==null else 0.875
	# Lift only the clearance query slightly to avoid treating floor contact as an obstacle.
	query.transform = Transform3D(Basis(Vector3.UP,heading),at+Vector3(0,center_y+0.06,0))
	var excluded: Array[RID] = [player.get_rid()]
	if is_instance_valid(transport_visual.body): excluded.append(transport_visual.body.get_rid())
	query.exclude = excluded
	query.collision_mask = player.collision_mask
	return get_world_3d().direct_space_state.intersect_shape(query,1).is_empty()

func sync_transport() -> void:
	if not survival.transport.owned: return
	if not is_instance_valid(transport_visual.body): transport_visual.setup()
	var p: Vector2 = survival.transport.parked
	var local: Vector2 = presenter.origin.to_local(p)
	var shown: bool = presenter.presented.has(WorldModel.cell_at(p))
	var at: Vector3 = player.position if driving else Vector3(local.x,presenter.surface_height_at(p)+0.10,local.y)
	transport_visual.sync(at,survival.transport.yaw,not driving,shown)

func vehicle_action(action: String,pos: Vector2) -> void:
	var v = survival.transport
	if not v.owned or (not driving and pos.distance_to(v.parked)>3.4):
		survival.announce("Acércate a tu vehículo")
		return
	match action:
		"refuel_vehicle":
			survival.announce("Combustible añadido" if v.refuel(survival.inventory) else "Sin combustible o tanque lleno")
		"repair_vehicle":
			survival.announce("Vehículo reparado" if v.repair(survival.inventory) else "Requiere 2 chatarra y daño")
		"drive_vehicle":
			if driving:
				var exit: Vector3 = Vector3.INF
				for offset in [player.transform.basis.x*1.8,-player.transform.basis.x*1.8,player.transform.basis.z*2.6,-player.transform.basis.z*2.6]:
					var candidate: Vector3 = player.position+offset
					var p: Vector2 = presenter.origin.to_world(Vector2(candidate.x,candidate.z))
					candidate.y = presenter.surface_height_at(p)+0.10
					if presenter.presented.has(WorldModel.cell_at(p)) and vehicle_clear(candidate,0.0,walk_shape):
						exit = candidate
						break
				if not exit.is_finite():
					survival.announce("No hay espacio para bajar")
					return
				driving = false
				player.get_child(0).shape = walk_shape
				player.get_child(0).position.y = 0.875
				player.position = exit
				player.reset_physics_interpolation()
				_clear_attack_input()
				player_visual.show()
				survival.announce("Vehículo estacionado")
			else:
				var local: Vector2 = presenter.origin.to_local(v.parked)
				var at = Vector3(local.x,presenter.surface_height_at(v.parked)+0.10,local.y)
				if not footprint_loaded(v.parked,v.yaw,Transport.SIZE) or not vehicle_clear(at,v.yaw):
					survival.announce("Vehículo bloqueado")
					return
				driving = true
				player.position = at
				player.rotation.y = v.yaw
				player.reset_physics_interpolation()
				player.get_child(0).shape = drive_shape
				player.get_child(0).position.y = Transport.COLLIDER_Y
				player_visual.hide()
				melee.cancel()
				player_visual.cancel_strike()
				_clear_attack_input()
				survival.announce("Conduciendo. Usa el control de movimiento.")
			player.motion.reset()
			player.velocity = Vector3.ZERO
			survival_hud.bag.hide()
	sync_transport()

func transition_interior(entering: bool,pos: Vector2 = Vector2.ZERO) -> void:
	if changing_interior: return
	if entering and supports_continuous(humans.supplies.entry_nearby(pos)):
		enter_interior(pos)
		return
	if not entering and continuous_active:
		survival.announce("Camina por la puerta para salir")
		return
	changing_interior = true
	touch.set_active(false)
	var fade := create_tween()
	fade.tween_property(interior_fade,"color:a",1.0,0.12)
	await fade.finished
	if entering:
		enter_interior(pos)
	else:
		leave_interior()
	fade = create_tween()
	fade.tween_property(interior_fade,"color:a",0.0,0.16)
	await fade.finished
	changing_interior = false

func operate_door(site: String,action: String,inside: bool) -> void:
	if site.is_empty() or not humans.supplies.active.has(site):
		survival.announce("Acércate a la puerta")
		return
	var door_room: Node3D = continuous_room if site==continuous_site else continuous_parked.get(site,{}).get("room")
	var door_portal = continuous_portal if site==continuous_site else continuous_parked.get(site,{}).get("portal")
	if is_instance_valid(door_room) and action=="door_toggle" and survival.interiors.door(site)=="open" and (door_room.blocks_close("entrance",player.position) or (door_portal!=null and door_portal.encounter.blocks_close(door_room,"entrance"))):
		survival.announce("Aparta el cuerpo del paso")
		return
	if not survival.interiors.operate(site,action,inside):
		survival.announce("La puerta no puede cambiar de estado")
		return
	var state: String = survival.interiors.door(site)
	if site==continuous_site and is_instance_valid(continuous_room):
		continuous_room.set_door(state)
		continuous_room.show_reinforcement(survival.interiors.occupation.strength(site))
		continuous_room.set_continuous_cutaway(continuous_active,continuous_near)
	if is_instance_valid(door_room) and site!=continuous_site:
		door_room.set_door(state)
		door_room.show_reinforcement(survival.interiors.occupation.strength(site))
	if inside:
		interior.set_door(state)
		interior.show_reinforcement(survival.interiors.occupation.strength(site))
	world.noise.report_player(humans.supplies.active[site].position,"door_force" if action=="door_force" else "door")
	ambience.play_effect("house" if action=="door_force" else "creak")
	var labels := {"closed":"Puerta cerrada","open":"Puerta abierta","barred":"Puerta atrancada","broken":"Puerta forzada"}
	var strength: int = survival.interiors.occupation.strength(site)
	survival.announce("Barricada: %d/3"%strength if strength>0 and action=="door_force" else labels[state])

func enter_interior(pos: Vector2) -> bool:
	if driving:
		survival.announce("Estaciona antes de entrar")
		return false
	var site: String = humans.supplies.entry_nearby(pos)
	if site=="":
		survival.announce("Acércate a la puerta de la fachada (E o G)")
		return false
	if global_sim.incidents.burning(site):
		survival.announce("El edificio está ardiendo")
		return false
	if survival.interiors.door(site)=="barred":
		if survival.interiors.occupation.owner(site)=="player": operate_door(site,"door_toggle",false)
		else:
			survival.announce("Entrada atrancada. Fuerza la puerta o busca otro edificio.")
			return false
	if survival.interiors.door(site)=="closed": operate_door(site,"door_toggle",false)
	if supports_continuous(site):
		prepare_continuous_house(pos,site)
		if not is_instance_valid(continuous_room) or continuous_site!=site:
			survival.announce("Interior aún ocupado o no disponible")
			return false
		survival.announce("Puerta abierta · camina hacia dentro")
		return true
	exterior_position = player.position
	interior_site = site
	interior_floor = 0
	var site_data: Dictionary = humans.supplies.active[site]
	var old_levels: Array[int] = InteriorLevels.available(site_data.interior_kind,site,world_seed)
	building_levels = Architecture.levels(site_data.architecture,old_levels.has(-1))
	floor_cache.clear()
	var first: Dictionary = build_interior_floor(0)
	interior = first.room
	interior_encounter = first.encounter
	floor_cache[0] = first
	interior_encounter.survivors.materialize_residents(humans,interior,interior_encounter,site,humans.supplies.active[site].position,interior.entry_point()+Vector2(0,-1.10),survival.interiors.occupation)
	interior_tick = 0.0
	indoor_step_clock = 0.0
	interior_encounter.routes.update(interior)
	var entry: Vector2 = interior.entry_point()+Vector2(0,-1.10)
	if not interior_encounter.routes.free_point(entry,0.32): entry = interior.entry_point()
	if not interior_encounter.routes.free_point(entry,0.32):
		var cell: Vector2i = interior_encounter.routes.closest_cell(entry)
		if interior_encounter.routes.grid.region.has_point(cell): entry = Vector2(cell)*interior_encounter.routes.STEP
	player.position = interior.to_global(Vector3(entry.x,0.15,entry.y))
	player.reset_physics_interpolation()
	player.motion.reset()
	player.velocity = Vector3.ZERO
	melee.cancel()
	player_visual.cancel_strike()
	_clear_attack_input()
	survival_hud.bag.hide()
	resource_marker.hide()
	entrance_marker.hide()
	visual_fx.contacts.hide()
	visual_fx.freeze()
	camera.size = clampf(maxf(interior.room_width,interior.room_depth)*1.30,8.5,15.0)
	camera.position = player.position+Vector3(6,9,6)
	camera.look_at(player.position+Vector3(0,0.5,0))
	interior_fog_before = environment.fog_enabled
	environment.fog_enabled = false
	sun.hide()
	interior_light_clock = 0.0
	refresh_interior_light()
	ambience.enter_interior()
	camera_visibility.clear()
	for adapter in [presenter,zombies,human_visuals,wildlife,camp_visuals,transport_visual,expeditions]: adapter.hide()
	var first_visit: bool = survival.interiors.discover(site,global_sim.clock.day())
	var clue: String = ExplorationSites.hint(site_data.get("landmark",""))
	survival.announce(clue if first_visit and not clue.is_empty() else "E: registrar · H: empujar · R: refugio · B: barricada · G: salir")
	refresh_interior_ui(interior.nearest(player.position,player),Vector2(entry.x,entry.y))
	return true

func supports_continuous(site: String) -> bool:
	if not continuous_green_enabled or world_seed!=194: return false
	if site in [CONTINUOUS_SITE,CONTINUOUS_TILE_SITE] or (TwoStorey.enabled and site==TwoStorey.SITE): return true
	return continuous_regional_enabled and bool(humans.supplies.active.get(site,{}).get("regional_house",false))

func continuous_has_actors() -> bool:
	return continuous_portal!=null and (not continuous_portal.encounter.reserved.is_empty() or not continuous_portal.encounter.survivors.reserved.is_empty() or (continuous_vertical_ai!=null and (not continuous_vertical_ai.reserved(false).is_empty() or not continuous_vertical_ai.reserved(true).is_empty())))

func continuous_context() -> Dictionary:
	return {"home":continuous_home,"room":continuous_room,"portal":continuous_portal,"cutaway":continuous_cutaway,"near":continuous_near,"upper":continuous_upper,"upper_encounter":continuous_upper_encounter,"vertical":continuous_vertical_ai,"stairs":continuous_stairs}

func park_continuous_house() -> void:
	# Keep the actual nodes and encounters attached: no release or actor relocation.
	if continuous_parked.size()>=REGIONAL_PARKED_LIMIT:
		var oldest: String = continuous_parked.keys()[0]
		var context: Dictionary = continuous_parked[oldest]
		residency.suspend(oldest,context,world,humans)
		dispose_parked_continuous(oldest,context)
	continuous_parked[continuous_site] = continuous_context()
	continuous_home = null
	continuous_room = null
	continuous_portal = null
	continuous_cutaway = {}
	continuous_upper = null
	continuous_upper_encounter = null
	continuous_vertical_ai = null
	continuous_stairs = null
	continuous_site = ""

func resume_continuous_house(site: String) -> void:
	var context: Dictionary = continuous_parked[site]
	continuous_parked.erase(site)
	continuous_site = site
	continuous_home = context.home
	continuous_room = context.room
	continuous_portal = context.portal
	continuous_cutaway = context.cutaway
	continuous_near = context.near
	continuous_upper = context.upper
	continuous_upper_encounter = context.upper_encounter
	continuous_vertical_ai = context.vertical
	continuous_stairs = context.stairs
	continuous_room.set_door(survival.interiors.door(site))
	continuous_room.show_reinforcement(survival.interiors.occupation.strength(site))

func continuous_steer(p: Vector2,goal: Vector2,actor: Dictionary,amount: float,route_id: String = "") -> Vector2:
	var portals: Array = []
	if continuous_portal!=null: portals.append(continuous_portal)
	for context in continuous_parked.values(): portals.append(context.portal)
	for portal in portals:
		if not is_instance_valid(portal.room) or p.distance_squared_to(portal.world_at(portal.exit))>=256.0: continue
		var q: Vector2 = portal.local_at(goal)
		if absf(q.x)<portal.room.room_width*0.5 and q.y>=-portal.edge and q.y<=portal.edge+1.8:
			return portal.steer(p,goal,actor,amount,route_id)
	return zombies.routes.advance(p,goal,actor,amount,route_id)

func evict_distant_continuous(pos: Vector2) -> void:
	if continuous_active: return
	for site in continuous_parked.keys():
		var data: Dictionary = humans.supplies.active.get(site,{})
		if data.is_empty() or pos.distance_to(data.position)>Residency.DISTANCE:
			var context: Dictionary = continuous_parked[site]
			residency.suspend(site,context,world,humans)
			dispose_parked_continuous(site,context)
	if continuous_portal!=null:
		var data: Dictionary = humans.supplies.active.get(continuous_site,{})
		if data.is_empty() or pos.distance_to(data.position)>Residency.DISTANCE:
			residency.suspend(continuous_site,continuous_context(),world,humans)
			release_continuous_house()

func clean_parked_continuous() -> void:
	for site in continuous_parked.keys():
		var context: Dictionary = continuous_parked[site]
		if is_instance_valid(context.room) and context.room.is_inside_tree(): continue
		residency.suspend(site,context,world,humans)
		dispose_parked_continuous(site,context)

func dispose_parked_continuous(site: String,context: Dictionary) -> void:
	context.portal.encounter.release(world,Vector2.INF,humans)
	if context.vertical!=null: context.upper_encounter.release(world,Vector2.INF,humans)
	context.portal.clear_bindings()
	if is_instance_valid(context.home): context.home.remove_meta("continuous_pilot")
	ContinuousCutaway.restore(context.cutaway.get("originals",{}))
	if is_instance_valid(context.room):
		if context.room.get_parent()!=null: context.room.get_parent().remove_child(context.room)
		context.room.queue_free()
	continuous_parked.erase(site)

func release_continuous_house() -> void:
	if continuous_portal!=null:
		continuous_portal.encounter.release(world,Vector2.INF,humans)
		if continuous_vertical_ai!=null:
			continuous_upper_encounter.release(world,Vector2.INF,humans)
		continuous_portal.clear_bindings()
	continuous_portal = null
	continuous_vertical_ai = null
	continuous_upper_encounter = null
	continuous_upper = null
	continuous_stairs = null
	if is_instance_valid(continuous_home): continuous_home.remove_meta("continuous_pilot")
	ContinuousCutaway.restore(continuous_cutaway.get("originals",{}))
	continuous_cutaway.clear()
	if is_instance_valid(continuous_room):
		if continuous_room.get_parent()!=null: continuous_room.get_parent().remove_child(continuous_room)
		continuous_room.queue_free()
	continuous_room = null
	continuous_home = null
	continuous_site = ""

func prepare_continuous_house(pos: Vector2,requested: String = "") -> void:
	if not continuous_green_enabled or world_seed!=194: return
	clean_parked_continuous()
	if continuous_portal!=null and (not is_instance_valid(continuous_room) or not continuous_room.is_inside_tree()):
		residency.suspend(continuous_site,continuous_context(),world,humans)
		release_continuous_house()
	if continuous_active: return
	var selected: String = ""
	var nearest: float = 9.0
	var candidates: Array = [CONTINUOUS_SITE,CONTINUOUS_TILE_SITE]
	if TwoStorey.enabled: candidates.append(TwoStorey.SITE)
	if continuous_regional_enabled:
		for site in humans.supplies.active:
			var candidate_info: Dictionary = humans.supplies.active[site]
			if candidate_info.get("regional_house",false) and pos.distance_squared_to(candidate_info.position)<81.0: candidates.append(site)
	for candidate in candidates:
		if not humans.supplies.active.has(candidate): continue
		var info: Dictionary = humans.supplies.active[candidate]
		if not presenter.presented.has(info.cell): continue
		var distance: float = pos.distance_to(info.position)
		if candidate==requested and distance<9.0:
			selected = candidate
			break
		if distance<nearest:
			selected = candidate
			nearest = distance
	if is_instance_valid(continuous_room):
		var current: Dictionary = humans.supplies.active.get(continuous_site,{})
		var unavailable: bool = current.is_empty() or not presenter.presented.has(current.get("cell"))
		var distance: float = pos.distance_to(current.position) if not current.is_empty() else INF
		var switching: bool = not selected.is_empty() and selected!=continuous_site and (selected==requested or nearest+1.5<distance)
		if unavailable or distance>Residency.DISTANCE or (distance>13.0 and not continuous_has_actors()):
			residency.suspend(continuous_site,continuous_context(),world,humans)
			release_continuous_house()
		elif switching:
			if continuous_has_actors(): park_continuous_house()
			else: release_continuous_house()
		else:
			if not residency.sleeping.is_empty(): residency.resume(continuous_site,continuous_context(),world,humans)
			return
	if selected.is_empty(): return
	if continuous_parked.has(selected):
		resume_continuous_house(selected)
		return
	var data: Dictionary = humans.supplies.active[selected]
	var chunk: Node3D = presenter.presented.get(data.cell)
	if not is_instance_valid(chunk): return
	for child in chunk.get_children():
		if child.get_meta("building_id","")==selected and (child.has_node("CasaModelo") or child.has_node("CasaTejas") or child.has_node("CasaDosPlantas") or child.has_node("RegionalHouseShell")):
			continuous_home = child
			break
	if not is_instance_valid(continuous_home): return
	continuous_site = selected
	camera_visibility.clear()
	continuous_home.set_meta("continuous_pilot",true)
	continuous_room = Interior.new()
	continuous_room.name = "ContinuousGroundFloor"
	continuous_home.add_child(continuous_room)
	if continuous_home.has_node("RegionalHouseShell"):
		continuous_room.rotation.y=atan2(data.front.x,data.front.y)
	var house_profile: Dictionary = data.architecture.duplicate()
	continuous_room.setup_architecture(Vector3.ZERO,data.interior_kind,continuous_site,world_seed,0,house_profile,false)
	restore_interior_room(continuous_room,0,data,continuous_site)
	continuous_near=continuous_room.global_basis.inverse()*camera.global_basis.z
	continuous_cutaway=ContinuousCutaway.build(continuous_home,continuous_room,continuous_near)
	continuous_room.set_continuous_cutaway(false,continuous_near)
	install_continuous_approach()
	continuous_portal = ContinuousPortal.new()
	continuous_portal.setup(continuous_room,presenter,zombies.routes.advance)
	if house_profile.get("regional_upper",false) or continuous_site==TwoStorey.SITE or ((continuous_vertical_enabled or residency.needs_upper(continuous_site)) and continuous_site==CONTINUOUS_SITE):
		continuous_upper = Interior.new()
		continuous_upper.name = "ContinuousUpperFloor"
		continuous_room.add_child(continuous_upper)
		var profile: Dictionary = house_profile.duplicate()
		profile["stair_opening"] = ContinuousStairs.HOLE
		continuous_upper.setup_architecture(Vector3(0,ContinuousStairs.RISE,0),data.interior_kind,continuous_site,world_seed,1,profile,false)
		continuous_upper_encounter = restore_interior_room(continuous_upper,1,data,continuous_site).encounter
		continuous_stairs = ContinuousStairs.new()
		continuous_stairs.name = "ContinuousStairs"
		continuous_room.add_child(continuous_stairs)
		continuous_stairs.build(continuous_upper)
		continuous_upper_encounter.routes.update(continuous_upper)
		continuous_portal.upper_encounter = continuous_upper_encounter
		continuous_vertical_ai = ContinuousVerticalAI.new()
		continuous_vertical_ai.setup(continuous_room,continuous_upper,continuous_portal.encounter,continuous_upper_encounter,continuous_stairs,player)
	residency.resume(continuous_site,continuous_context(),world,humans)


func step_current_continuous_portal(delta: float) -> float:
	if continuous_portal==null or not is_instance_valid(continuous_room): return 0.0
	var q: Vector3 = continuous_room.to_local(player.position)
	var isolated: bool = continuous_active and is_instance_valid(continuous_stairs) and (interior_floor==1 or continuous_stairs.on_stair(q))
	var target: Vector2 = Vector2(q.x,q.z) if not isolated else Vector2(0,-continuous_room.room_depth-8.0)
	var damage: float = continuous_portal.step(world,humans,continuous_site,target,delta,reserved_on_floors(false),reserved_on_floors(true),not isolated,not residency.has_site(continuous_site))
	if isolated: damage = 0.0
	if continuous_vertical_ai!=null and is_instance_valid(continuous_stairs):
		var upper_target: Vector2 = Vector2(q.x,q.z) if continuous_active and interior_floor==1 else Vector2(0,-continuous_room.room_depth-8.0)
		var upper_damage: float = continuous_upper_encounter.step(world,continuous_upper,upper_target,delta,humans)
		continuous_upper_encounter.survivors.step(humans,world,continuous_upper,continuous_upper_encounter,continuous_site,upper_target,delta)
		if continuous_active and interior_floor==1: damage += upper_damage
		damage += continuous_vertical_ai.step(world,humans,q,interior_floor if continuous_active else 0,delta)
	return damage

func step_continuous_portal(delta: float) -> float:
	if continuous_portal!=null and not residency.sleeping.is_empty(): residency.resume(continuous_site,continuous_context(),world,humans)
	var damage: float = step_current_continuous_portal(delta)
	# Other occupied homes keep their own simulation and identities while the
	# player visits this home. Actor reservations are global across both portals.
	clean_parked_continuous()
	for site in continuous_parked:
		var context: Dictionary = continuous_parked[site]
		var other = context.portal
		if residency.has_site(site): residency.resume(site,context,world,humans)
		var local: Vector3 = context.room.to_local(player.position)
		damage += other.step(world,humans,site,Vector2(local.x,local.z),delta,reserved_on_floors(false),reserved_on_floors(true),true,not residency.has_site(site))
		if context.vertical!=null:
			var remote: Vector2 = Vector2(local.x,local.z)
			context.upper_encounter.step(world,context.upper,remote,delta,humans)
			context.upper_encounter.survivors.step(humans,world,context.upper,context.upper_encounter,site,remote,delta)
			context.vertical.step(world,humans,local,0,delta)
	for id in reserved_on_floors(false):
		if zombies.actors.has(id):
			zombies.recycle(zombies.actors[id])
			zombies.actors.erase(id)
	for id in reserved_on_floors(true):
		if human_visuals.actors.has(id):
			var node: Node3D = human_visuals.actors[id]
			node.hide()
			node.process_mode = Node.PROCESS_MODE_DISABLED
			node.get_child(0).cancel_strike()
			node.get_child(0).reset_animation_lod()
			node.get_child(0).set_frozen(true)
			human_visuals.pool.append(node)
			human_visuals.actors.erase(id)
	return damage

func install_continuous_approach() -> void:
	# The approved facade is raised above the street by about half a metre.
	# Match the terrain with a real sloped entrance, not a position correction.
	var d: float = continuous_room.room_depth*0.5
	var start: Vector3 = continuous_room.to_global(Vector3(0,0,d+1.8))
	var world_start: Vector2 = presenter.origin.to_world(Vector2(start.x,start.z))
	var bottom: float = presenter.surface_height_at(world_start)-continuous_home.global_position.y+0.035
	var upper: Vector3 = Vector3(0,0.018,d-0.10)
	var lower: Vector3 = Vector3(0,bottom,d+1.80)
	var span: float = upper.distance_to(lower)
	var slope: float = atan2(upper.y-lower.y,lower.z-upper.z)
	var ramp: StaticBody3D = StaticBody3D.new()
	ramp.name = "ContinuousEntryRamp"
	continuous_room.add_child(ramp)
	ramp.rotation.x = slope
	ramp.position = (upper+lower)*0.5-ramp.basis.y*0.08
	var size := Vector3(1.25,0.16,span)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	ramp.add_child(shape)
	var visual := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	visual.mesh = mesh
	visual.material_override = PhotoSurfaces.architecture("plaster_worn",Color("#969181"),2.5)
	ramp.add_child(visual)

func continuous_crossed_inside() -> bool:
	if not is_instance_valid(continuous_room) or continuous_active: return false
	if continuous_room.entrance_state not in ["open","broken"]: return false
	var point: Vector3 = continuous_room.to_local(player.position)
	return absf(point.x)<continuous_room.room_width*0.5-0.20 and point.z<continuous_room.room_depth*0.5-0.20 and point.z>-continuous_room.room_depth*0.5 and absf(point.y)<0.55

func set_continuous_shell(active: bool) -> void:
	if active:
		continuous_shell.clear()
		var nodes: Array[Node3D] = ContinuousCutaway.shell_nodes(continuous_home)
		for node in nodes:
			continuous_shell[node] = node.visible
			node.hide()
	else:
		for node in continuous_shell:
			if is_instance_valid(node): node.visible = continuous_shell[node]
		continuous_shell.clear()
	continuous_cutaway.node.visible=active
	continuous_room.set_continuous_cutaway(active,continuous_near)
	if continuous_site==TwoStorey.SITE or (is_instance_valid(continuous_home) and continuous_home.has_node("RegionalHouseShell/RegionalUpperShell")):
		if is_instance_valid(continuous_upper):
			continuous_upper.set_continuous_cutaway(active and interior_floor==1,continuous_near)
			continuous_upper.door_mesh.hide()
		ContinuousCutaway.select_floor(continuous_cutaway,interior_floor)

func activate_continuous_house() -> void:
	if not continuous_crossed_inside(): return
	continuous_active = true
	interior = continuous_room
	interior_site = continuous_site
	interior_floor = 0
	building_levels.assign([0,1] if is_instance_valid(continuous_stairs) else [0])
	interior_encounter = continuous_portal.encounter
	floor_cache[0] = {"room":interior,"encounter":interior_encounter}
	if is_instance_valid(continuous_stairs):
		floor_cache[1] = {"room":continuous_upper,"encounter":continuous_upper_encounter}
		continuous_stairs.level = 0
		continuous_stairs.set_view(true,0)
	var _site_data: Dictionary = humans.supplies.active[interior_site]
	# Saved exit reference is only used by legacy persistence; no player relocation.
	exterior_position = player.position
	interior_encounter.routes.update(interior)
	var local: Vector3 = interior.to_local(player.position)
	# Residents already outside must walk in through the portal; do not spawn them inside.
	interior_tick = 0.0
	indoor_step_clock = 0.0
	interior_light_clock = 0.0
	set_continuous_shell(true)
	refresh_interior_light()
	ambience.enter_interior()
	entrance_marker.hide()
	resource_marker.hide()
	survival.interiors.discover(interior_site,global_sim.clock.day())
	refresh_interior_ui(interior.nearest(player.position,player),Vector2(local.x,local.z))

func deactivate_continuous_house() -> void:
	if not continuous_active: return
	# Keep the same encounter alive after the player crosses the threshold.
	set_continuous_shell(false)
	if is_instance_valid(continuous_stairs): continuous_stairs.set_view(false,0)
	floor_cache.clear()
	building_levels.clear()
	continuous_active = false
	interior = null
	interior_encounter = null
	interior_site = ""
	interior_floor = 0
	ambience.leave_interior()
	survival_hud.bag.hide()
	survival_hud.zone_status.show()
	hud_clock = 1.0

func build_interior_floor(level: int) -> Dictionary:
	var room = Interior.new()
	add_child(room)
	var site_data: Dictionary = humans.supplies.active[interior_site]
	var profile: Dictionary = site_data.architecture
	room.setup_architecture(Vector3(exterior_position.x,60.0+Architecture.elevation(profile,level),exterior_position.z),site_data.interior_kind,interior_site,world_seed,level,profile,building_levels.size()>1)
	return restore_interior_room(room,level,site_data,interior_site)

func restore_interior_room(room,level: int,site_data: Dictionary,site: String) -> Dictionary:
	if level==0:
		room.set_door(survival.interiors.door(site))
		room.show_reinforcement(survival.interiors.occupation.strength(site))
	var fixtures: Dictionary = {}
	for id in room.fixture_nodes:
		fixtures[id] = survival.interiors.fixture(site,floor_fixture_id(level,id))
	room.restore_fixtures(fixtures)
	var damage: Dictionary = {}
	var stored: Dictionary = survival.interiors.furniture_damage.get(site,{})
	for id in room.damage.props:
		if stored.has(id): damage[id] = stored[id]
	if not room.damage.restore(room,damage):
		push_warning("Invalid furniture arrangement for "+site+" floor "+str(level))
		for id in damage: stored.erase(id)
	room.apply_exploration_story(site_data.get("landmark",""),site_data.get("history",""))
	room.show_searched(survival.interiors.searched.get(site,{}))
	return {"room":room,"encounter":InteriorEncounter.new()}

func floor_fixture_id(level: int,id: String) -> String:
	if level==1 and id in ["window_left","window_right"]: return id.replace("window_","window_upper_")
	return id

func reserved_on_floors(human: bool) -> Dictionary:
	var result: Dictionary = {}
	residency.add_reserved(result,human)
	if continuous_portal!=null: result.merge(continuous_portal.encounter.survivors.reserved if human else continuous_portal.encounter.reserved)
	if continuous_vertical_ai!=null and is_instance_valid(continuous_stairs): result.merge(continuous_vertical_ai.reserved(human))
	for context in continuous_parked.values():
		result.merge(context.portal.encounter.survivors.reserved if human else context.portal.encounter.reserved)
		if context.vertical!=null: result.merge(context.vertical.reserved(human))
	for entry in floor_cache.values():
		var encounter: InteriorEncounter = entry.encounter
		result.merge(encounter.survivors.reserved if human else encounter.reserved)
	return result

# A distant reservation suppresses outdoor duplication, not local refuge actions.
func current_home_has_actors(human: bool) -> bool:
	for entry in floor_cache.values():
		var encounter = entry.encounter
		if not (encounter.survivors.reserved if human else encounter.reserved).is_empty(): return true
	for r in residency.sleeping.values():
		if r.site==interior_site and r.human==human: return true
	return false

func switch_floor(direction: int) -> void:
	if changing_interior or melee.active() or not interior.near_stairs(player.position):
		survival.announce("Acércate al descansillo sin atacar")
		return
	var next: int = InteriorLevels.adjacent(building_levels,interior_floor,direction)
	if next==interior_floor:
		survival.announce("No hay otra planta en esa dirección")
		return
	changing_interior = true
	touch.set_active(false)
	var fade := create_tween()
	fade.tween_property(interior_fade,"color:a",1.0,0.12)
	await fade.finished
	var old_room: Node3D = interior
	var old_encounter: InteriorEncounter = interior_encounter
	var old_landing: Vector2 = old_room.stair_landing
	var target: Dictionary = floor_cache.get(next,{})
	if target.is_empty():
		target = build_interior_floor(next)
		floor_cache[next] = target
	else:
		add_child(target.room)
	var target_room: Node3D = target.room
	var target_encounter: InteriorEncounter = target.encounter
	target_encounter.routes.update(target_room)
	var spawn: Vector2 = Vector2.INF
	if target_room.stair_landing.is_finite():
		spawn = InteriorLevels.spawn(target_room,target_encounter.routes,target_room.stair_landing,func(p: Vector2) -> bool: return target_encounter.occupied(p,0.75) or target_encounter.survivors.occupied(p,0.75))
	if not spawn.is_finite():
		remove_child(target_room)
		survival.announce("El descansillo está bloqueado")
	else:
		var follower: Vector2 = target_room.stair_landing
		if follower.distance_to(spawn)>0.65 and not target_encounter.occupied(follower,0.75) and not target_encounter.survivors.occupied(follower,0.75):
			old_encounter.transfer_pursuer(target_encounter,target_room,old_landing,follower)
		remove_child(old_room)
		interior_floor = next
		interior = target_room
		interior_encounter = target_encounter
		player.position = interior.to_global(Vector3(spawn.x,0.15,spawn.y))
		player.reset_physics_interpolation()
		player.motion.reset()
		player.velocity = Vector3.ZERO
		melee.cancel()
		player_visual.cancel_strike()
		_clear_attack_input()
		visual_fx.freeze()
		camera.size = clampf(maxf(interior.room_width,interior.room_depth)*1.30,8.5,15.0)
		camera.position = player.position+Vector3(6,9,6)
		camera.look_at(player.position+Vector3(0,0.5,0))
		refresh_interior_light()
		survival.announce(InteriorLevels.label(next))
		refresh_interior_ui(interior.nearest(player.position,player),spawn)
	fade = create_tween()
	fade.tween_property(interior_fade,"color:a",0.0,0.16)
	await fade.finished
	changing_interior = false

func leave_interior() -> void:
	if continuous_active:
		deactivate_continuous_house()
		return
	if not is_instance_valid(interior): return
	var chase: Vector2 = presenter.origin.to_world(Vector2(exterior_position.x,exterior_position.z)) if health>0.0 and survival.interiors.door(interior_site) in ["open","broken"] else Vector2.INF
	for level in floor_cache:
		var entry: Dictionary = floor_cache[level]
		entry.encounter.release(world,chase if level==0 else Vector2.INF,humans)
		var room: Node3D = entry.room
		if room.is_inside_tree(): remove_child(room)
		room.queue_free()
	floor_cache.clear()
	building_levels.clear()
	interior_floor = 0
	interior_encounter = null
	visual_fx.freeze()
	interior = null
	interior_site = ""
	player.position = exterior_position
	player.reset_physics_interpolation()
	player.velocity = Vector3.ZERO
	player.motion.reset()
	_clear_attack_input()
	camera.size = exterior_zoom
	for adapter in [presenter,zombies,human_visuals,wildlife,camp_visuals,expeditions]: adapter.show()
	sync_transport()
	visual_fx.contacts.show()
	sun.show()
	environment.fog_enabled = interior_fog_before
	ambience.leave_interior()
	survival_hud.bag.hide()
	survival_hud.zone_status.show()
	hud_clock = 1.0
	update_view()

func refresh_interior_light() -> void:
	var hour: float = global_sim.clock.hour()
	var weather: int = Conditions.weather_at(world_seed,global_sim.clock.seconds)
	if continuous_active:
		interior.refresh_atmosphere(hour,weather,quality.level)
		return
	var day: float = Conditions.daylight(hour)
	environment.ambient_light_color = Conditions.ambient_color(hour,weather).lerp(Color("#dad6c9"),day*0.45)
	# Readable cutaway even with no windows; darkness remains visible at night.
	environment.ambient_light_energy = lerpf(0.32,0.62,day)
	if interior.floor_id==-1: environment.ambient_light_energy = 0.28
	environment.background_color = Color("#202629").lerp(Color("#41494a"),Conditions.daylight(hour))
	# Indoor readability is independent from the outdoor grade.
	environment.adjustment_brightness = 1.0
	environment.adjustment_contrast = 1.05
	environment.adjustment_saturation = 0.90
	interior.refresh_atmosphere(hour,weather,quality.level)

func interior_direction(world_direction:Vector2) -> Vector2:
	if not continuous_active: return world_direction
	var local:Vector3=interior.global_basis.inverse()*Vector3(world_direction.x,0,world_direction.y)
	return Vector2(local.x,local.z).normalized()

func step_interior(delta: float) -> void:
	var modal: bool = combat_modal_open()
	touch.set_active(mobile_controls and not modal)
	if modal: _clear_attack_input()
	var axis: Vector2 = touch.move_axis if mobile_controls else player.input_axis()
	var direction: Vector3 = ScreenInput.world_direction(camera,axis)*survival.movement_factor()
	if melee.active(): direction *= 0.45
	if modal:
		direction = Vector3.ZERO
		player.motion.reset()
	player.move_input(direction,false,delta)
	if continuous_active:
		if is_instance_valid(continuous_stairs):
			var next: int = continuous_stairs.floor_for(continuous_room.to_local(player.position))
			if next!=interior_floor:
				interior_floor = next
				interior = continuous_upper if next==1 else continuous_room
				interior_encounter = continuous_upper_encounter if next==1 else continuous_portal.encounter
				continuous_stairs.set_view(true,next)
				if continuous_site==TwoStorey.SITE or (is_instance_valid(continuous_home) and continuous_home.has_node("RegionalHouseShell/RegionalUpperShell")):
					continuous_upper.set_continuous_cutaway(next==1,continuous_near)
					continuous_upper.door_mesh.hide()
					ContinuousCutaway.select_floor(continuous_cutaway,next)
				refresh_interior_light()
		if interior_floor==0 and continuous_room.to_local(player.position).z>continuous_room.room_depth*0.5+0.40:
			deactivate_continuous_house()
			return
	elif interior_floor==0 and interior.to_local(player.position).z>=interior.room_depth*0.5-0.07:
		transition_interior(false)
		return
	if direction.length_squared()>0.01:
		aim = Vector2(direction.x,direction.z).normalized()
	var actual_velocity = Vector2(player.get_real_velocity().x,player.get_real_velocity().z)
	var actual_speed: float = actual_velocity.length()
	var pos: Vector2 = humans.supplies.active[interior_site].position
	var local_player: Vector3 = interior.to_local(player.position)
	var local_point = Vector2(local_player.x,local_player.z)
	interior_light_clock += delta
	if interior_light_clock>=0.20:
		interior_light_clock = 0.0
		refresh_interior_light()
	ambience.step_inside(delta,interior,player.position,actual_speed*delta,global_sim.clock.hour(),global_sim.clock.seconds)
	indoor_step_clock = maxf(0.0,indoor_step_clock-delta)
	if actual_speed>0.15 and indoor_step_clock<=0.0:
		interior_encounter.hear_at(local_point,2.6)
		indoor_step_clock = 0.48
	var stair_transit: bool = continuous_active and is_instance_valid(continuous_stairs) and continuous_stairs.on_stair(continuous_room.to_local(player.position))
	var contact: bool = melee.advance(delta)
	if not melee.active() and not contact:
		var aim_axis: Vector2 = touch.aim_axis if touch.aim_axis.length()>0.12 else touch.remembered_aim
		var wanted: Vector3 = ScreenInput.world_direction(camera,aim_axis) if mobile_controls else ScreenInput.pointer_direction(camera,get_viewport().get_mouse_position(),player.position)
		if wanted.length_squared()>0.01: aim = Vector2(wanted.x,wanted.z).normalized()
	var pointer_clear: bool = get_viewport().gui_get_hovered_control()==null and get_viewport().get_visible_rect().has_point(get_viewport().get_mouse_position())
	var can_attack: bool = not modal
	var requested: bool = touch.wants_fire() if mobile_controls else (desktop_fire_buffer>0.0 or (desktop_fire_held and pointer_clear and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)))
	if contact and can_attack:
		var hit: Dictionary = continuous_vertical_ai.strike(world,continuous_room.to_local(player.position),interior_direction(melee.direction),melee.damage,melee.reach) if continuous_active and continuous_vertical_ai!=null else interior_encounter.strike(world,interior,local_point,interior_direction(melee.direction),melee.damage,melee.reach)
		if not hit.is_empty():
			survival.wear_weapon()
			var at: Vector3 = continuous_room.to_global(Vector3(hit.position.x,0.9+float(hit.height),hit.position.y)) if hit.has("height") else interior.to_global(Vector3(hit.position.x,0.9,hit.position.y))
			ambience.combat_impact(at,melee.style,bool(hit.killed))
			visual_fx.burst(at,true,at-player.position,bool(hit.killed))
		elif not stair_transit:
			strike_interior_prop(local_point,interior_direction(melee.direction),melee.reach,pos)
	if requested and can_attack and not melee.active() and not contact:
		if not mobile_controls and desktop_fire_buffer>0.0 and desktop_click_aim.length_squared()>0.01: aim = desktop_click_aim
		if melee.begin(aim,survival.melee_damage(),survival.weapon_profile()):
			desktop_fire_buffer = 0.0
			touch.consume_fire()
			player_visual.strike(melee.style,melee.windup,melee.duration-melee.windup)
			ambience.play_effect("swing")
			world.noise.report_player(pos,"melee")
			interior_encounter.hear_at(local_point,7.0)
	if melee.active() or contact: aim = melee.direction
	touch.advance(delta)
	desktop_fire_buffer = maxf(0.0,desktop_fire_buffer-delta)
	interior_encounter.admission_clock -= delta
	if not continuous_active and interior_floor==0 and interior_encounter.admission_clock<=0.0:
		interior_encounter.admission_clock = 0.65
		var reserved_zombies: Dictionary = reserved_on_floors(false)
		var reserved_humans: Dictionary = reserved_on_floors(true)
		if reserved_zombies.size()<InteriorEncounter.LIMIT and not interior_encounter.admit(world,interior,pos,local_point,zombies.routes.clear_line,reserved_zombies).is_empty(): survival.announce("¡Un infectado ha entrado!")
		if reserved_humans.size()<2 and not interior_encounter.survivors.admit(humans,interior,interior_encounter,interior_site,pos,local_point,zombies.routes.clear_line,reserved_humans).is_empty(): survival.announce("Un superviviente ha entrado")
	var damage: float = 0.0
	if continuous_active:
		damage = step_continuous_portal(delta)
	else:
		damage = interior_encounter.step(world,interior,local_point,delta,humans)
		interior_encounter.survivors.step(humans,world,interior,interior_encounter,interior_site,local_point,delta)
	if damage>0.0:
		melee.cancel()
		player_visual.cancel_strike()
		player_visual.react_hit()
		ambience.play_effect("hurt")
		survival.needs.zombie_wound(damage)
	player.face_motion(actual_velocity,aim,melee.active() or contact,delta)
	player_visual.animate_explorer(actual_speed,false,delta,melee.elapsed if melee.active() else -1.0)
	visual_fx.step(delta)
	update_movement_noise(pos,delta,actual_speed,false,true)
	global_sim.step(world,humans,delta,survival.refuge.camps,interior_site)
	survival.interiors.occupation.step(humans,survival.interiors,delta,interior_site,reserved_on_floors(true))
	interior_tick += delta
	if interior_tick>=0.25:
		var step: float = interior_tick
		interior_tick = 0.0
		var context: Dictionary = zombies.simulation_context(Vector2.INF)
		context["interior_reserved"] = reserved_on_floors(false)
		context["interior_humans"] = reserved_on_floors(true)
		context["interior_site"] = interior_site
		context["focus"] = pos
		context["hour"] = global_sim.clock.hour()
		context["distance_lod"] = true
		zombies.routes.begin_tick()
		context["advanced_steer"] = continuous_steer if continuous_portal!=null or not continuous_parked.is_empty() else zombies.routes.advance
		if continuous_portal!=null or not continuous_parked.is_empty(): context["steer"] = continuous_steer
		humans.step(world,presenter.presented,context,step)
		context["humans"] = humans.targets(context["interior_humans"])
		world.step(step,context)
		if continuous_active:
			var current: Vector2 = presenter.origin.to_world(Vector2(player.position.x,player.position.z))
			zombies.sync_visuals(current,step,world.simulation.attacks,reserved_on_floors(false))
			human_visuals.sync_visuals(current,step,reserved_on_floors(true))
		for id in world.simulation.human_damage:
			humans.hurt(id,float(world.simulation.human_damage[id]))
	var nearby: Dictionary = {} if stair_transit else interior.nearest(player.position,player)
	interior.highlight(nearby)
	if stair_transit: queued_action = ""
	if queued_action!="":
		var action: String = queued_action
		queued_action = ""
		if action in ["floor_up","floor_down"]:
			if continuous_active:
				survival.announce("Camina por las escaleras físicas" if is_instance_valid(continuous_stairs) else "Prototipo de planta baja")
				return
			switch_floor(1 if action=="floor_up" else -1)
			return
		elif action in ["leave_building","menu"]:
			if interior_floor!=0:
				survival.announce("Vuelve a planta baja por las escaleras")
			elif action=="menu" or interior.near_exit(player.position):
				if survival.interiors.door(interior_site)=="barred":
					survival.announce("Quita la tranca o fuerza la puerta")
				else:
					if survival.interiors.door(interior_site)=="closed": operate_door(interior_site,"door_toggle",true)
					if continuous_active: survival.announce("Camina por la puerta para salir")
					else: transition_interior(false)
					return
			else: survival.announce("Acércate a la puerta")
		elif action in ["door_toggle","door_force","door_bar"]:
			if interior_floor==0 and interior.near_exit(player.position):
				if action=="door_toggle" and survival.interiors.door(interior_site)=="open" and (interior.blocks_close("entrance",player.position) or interior_encounter.blocks_close(interior,"entrance")):
					survival.announce("Aparta el cuerpo del paso")
				else: operate_door(interior_site,action,true)
			else:
				var fixture: String = interior.nearby_fixture(player.position,player)
				if fixture.is_empty(): survival.announce("Acércate a una puerta o ventana")
				elif action=="door_toggle" and not fixture.begins_with("window_") and survival.interiors.fixture(interior_site,floor_fixture_id(interior_floor,fixture))=="open" and (interior.blocks_close(fixture,player.position) or interior_encounter.blocks_close(interior,fixture)):
					survival.announce("Aparta el cuerpo del paso")
				elif survival.interiors.operate_fixture(interior_site,floor_fixture_id(interior_floor,fixture),action):
					var state: String = survival.interiors.fixture(interior_site,floor_fixture_id(interior_floor,fixture))
					interior.set_fixture(fixture,state)
					world.noise.report_player(pos,"door_force" if action=="door_force" else "door")
					interior_encounter.hear_at(local_point,7.0 if action=="door_force" else 3.5)
					ambience.play_effect("house" if action=="door_force" else "creak")
					survival.announce(interior.fixture_title(fixture)+": "+{"closed":"cerrada","open":"abierta","barred":"atrancada","broken":"rota"}[state])
				else: survival.announce("No se puede operar en su estado actual")
		elif action=="claim_interior":
			claim_interior_refuge(pos)
		elif action=="reinforce_interior":
			reinforce_interior_refuge(pos)
		elif action=="push_furniture":
			if not melee.active(): push_interior_prop(local_point,interior_direction(aim),pos)
		elif action=="save" or action=="load":
			survival.announce("Sal del edificio para guardar o cargar")
		elif action=="loot" or action.begins_with("loot_"):
			if nearby.is_empty():
				survival.announce("Acércate a un contenedor")
			else:
				var item: String = survival.interiors.loot(interior_site,nearby.slot,nearby.items,action.trim_prefix("loot_") if action!="loot" else "",survival.inventory,humans.supplies)
				if not item.is_empty(): world.noise.report_player(pos,"inside_loot")
				interior.show_searched(survival.interiors.searched[interior_site])
				survival.announce("Recogido: "+item if not item.is_empty() else "Sin suministros disponibles o sin espacio")
		elif action in ["food","water","bandage","antiseptic","cooked_meat","raw_meat","dirty_water","splint","craft_splint","craft_bandage","craft_antiseptic","craft_bat","craft_axe","craft_spear","equip_bat","equip_axe","equip_spear","profession_medic","profession_builder","profession_hunter"]:
			if survival.act(action,pos,humans.supplies):
				var kind: int = survival.weapon_profile().kind
				if player_visual.weapon_kind!=kind: player_visual.set_weapon(kind)
		else:
			survival.announce("Esta acción requiere salir del edificio.")
	survival.survival_time += clampf(delta,0.0,0.25)
	var resting: bool = not modal and Input.is_physical_key_pressed(KEY_T) and not mobile_controls and actual_speed<0.10 and not melee.active() and not current_home_has_actors(false) and survival.interiors.occupation.owner(interior_site)=="player" and survival.interiors.door(interior_site) in ["closed","barred"] and interior_floor!=2
	survival.needs.step(delta,actual_speed>0.10,false,resting,1.6,Conditions.weather_at(world_seed,global_sim.clock.seconds) if interior_floor==2 else 0,global_sim.clock.hour(),interior_floor!=2)
	survival.feedback_time = maxf(0.0,survival.feedback_time-delta)
	if health<=0.0:
		leave_interior()
		enter_death()
		return
	if continuous_active:
		CameraVisibility.follow(camera,player.position,Vector3(13,15.5,13),delta)
		camera_visibility.step(camera,player.position,presenter.presented,delta)
	else: CameraVisibility.follow(camera,player.position,Vector3(6,9,6),delta)
	hud_clock += delta
	if hud_clock>=0.12:
		hud_clock = 0.0
		refresh_interior_ui(nearby,local_point)

func refresh_interior_ui(nearby: Dictionary,local_point: Vector2) -> void:
	touch.loot_available = not nearby.is_empty()
	touch.queue_redraw()
	survival_hud.refresh(survival,interior_site,humans.supplies.stores.get(interior_site,{}),0.0,true)
	survival_hud.camp_actions.hide()
	survival_hud.map_interior()
	survival_hud.refresh_noise(world.noise.player_signal())
	var room_name: String = ExplorationSites.label(humans.supplies.active[interior_site].get("landmark",""))
	if room_name.is_empty(): room_name = InteriorTypes.LABELS[humans.supplies.active[interior_site].interior_kind]
	var fixture_hint: String = interior.nearby_fixture(player.position,player)
	var prompt: String = "G: salir · J: puerta" if fixture_hint.is_empty() or interior.near_exit(player.position) else interior.fixture_title(fixture_hint)+" · J/K/L"
	status.text = room_name+" · "+InteriorLevels.label(interior_floor)+" · "+interior.zone_at(player.position)+" · "+(nearby.title+" (E)" if not nearby.is_empty() else prompt)
	if continuous_active and is_instance_valid(continuous_stairs): status.text += " · Escaleras físicas"
	elif interior.near_stairs(player.position): status.text += " · U: subir / N: bajar"
	if not interior.damage.target(interior,local_point,interior_direction(aim),1.25,false).is_empty(): status.text += " · H: empujar"
	if not interior_encounter.survivors.members.is_empty(): status.text += " · Supervivientes: %d"%interior_encounter.survivors.members.size()
	var ownership_label: String = occupation_label(interior_site)
	status.text += " · "+(ownership_label if not ownership_label.is_empty() else "R: reclamar")
	if survival.interiors.occupation.owner(interior_site)=="player": status.text += " · B: reforzar / T: descansar"
	survival_hud.zone_status.hide()

func occupation_label(site: String) -> String:
	var owner_id: String = survival.interiors.occupation.owner(site)
	if owner_id.is_empty(): return ""
	if owner_id=="player": return "Refugio propio"
	return str(humans.factions.membership.factions.get(owner_id,{}).get("name","Facción"))+" · propiedad"

func claim_interior_refuge(pos: Vector2) -> void:
	if interior_floor!=0 or current_home_has_actors(false) or current_home_has_actors(true):
		survival.announce("El edificio debe estar despejado")
		return
	# An occupied entrance cannot be claimed before the next coarse tick.
	for actor in humans.active.values():
		if actor.home.distance_to(pos)<=1.25 and actor.position.distance_to(pos)<=2.4:
			survival.announce("Hay residentes en este edificio")
			return
	if not survival.interiors.occupation.claim_player(interior_site,survival.inventory):
		survival.announce("Requiere edificio libre, 2 madera y 1 tela")
		return
	survival.gain("crafting",3)
	world.noise.report_player(pos,"build")
	survival.announce("Refugio propio establecido")

func reinforce_interior_refuge(pos: Vector2) -> void:
	if interior_floor!=0 or not interior.near_exit(player.position) or current_home_has_actors(false):
		survival.announce("Acércate a la entrada y despeja el edificio")
		return
	if not survival.interiors.occupation.reinforce(interior_site,survival.inventory,survival.interiors):
		survival.announce("Refugio propio, puerta cerrada, 2 madera y 1 chatarra")
		return
	interior.set_door("barred")
	interior.show_reinforcement(survival.interiors.occupation.strength(interior_site))
	world.noise.report_player(pos,"build")
	interior_encounter.hear_at(interior.entry_point(),5.0)
	survival.gain("crafting",2)
	survival.announce("Barricada reforzada · resistencia 3/3")

func push_interior_prop(origin: Vector2,direction: Vector2,pos: Vector2) -> void:
	var id: String = interior.damage.target(interior,origin,direction,1.25,false)
	var actors: Array[Vector2] = [origin]
	for entry in interior_encounter.members.values(): actors.append(entry.position)
	for entry in interior_encounter.survivors.members.values(): actors.append(entry.position)
	if id.is_empty() or not interior.damage.push(interior,id,direction,actors):
		survival.announce("No hay espacio para empujar")
		return
	survival.interiors.set_prop(interior_site,id,interior.damage.record(id))
	world.noise.report_player(pos,"door")
	interior_encounter.hear_at(origin,4.5)
	ambience.audio.play_at("creak",player.position,-17.0)
	survival.announce("Mueble desplazado")

func strike_interior_prop(origin: Vector2,direction: Vector2,reach: float,pos: Vector2) -> void:
	var id: String = interior.damage.target(interior,origin,direction,reach,true)
	if id.is_empty(): return
	if id.begins_with("window_"):
		if not survival.interiors.operate_fixture(interior_site,floor_fixture_id(interior_floor,id),"door_force"): return
		interior.set_fixture(id,"broken")
		var point: Vector3 = interior.fixture_nodes[id].at
		ambience.audio.play_at("glass_break",interior.to_global(point+Vector3.UP*0.7),-12.0)
		survival.announce("Cristal roto")
	else:
		if not interior.damage.strike(interior,id): return
		var record: Dictionary = interior.damage.record(id)
		survival.interiors.set_prop(interior_site,id,record)
		var node: Node3D = interior.damage.props[id].node
		ambience.audio.play_at("wood_break" if record.hits>=3 else "hit",node.global_position,-13.0)
		survival.announce("Mueble destruido" if record.hits>=3 else "Mueble dañado")
	survival.wear_weapon()
	world.noise.report_player(pos,"door_force")
	interior_encounter.hear_at(origin,8.0)

func resolve_melee(pos: Vector2) -> void:
	if continuous_portal!=null:
		var q: Vector3 = continuous_room.to_local(player.position)
		var dir: Vector3 = continuous_room.global_basis.inverse()*Vector3(melee.direction.x,0,melee.direction.y)
		var hit: Dictionary = continuous_vertical_ai.strike(world,q,Vector2(dir.x,dir.z),melee.damage,melee.reach) if continuous_vertical_ai!=null else continuous_portal.encounter.strike(world,continuous_room,Vector2(q.x,q.z),Vector2(dir.x,dir.z),melee.damage,melee.reach)
		if not hit.is_empty():
			survival.wear_weapon()
			var interior_hit_at: Vector3 = continuous_room.to_global(Vector3(hit.position.x,0.9+float(hit.get("height",continuous_portal.height_at(hit.position))),hit.position.y))
			ambience.combat_impact(interior_hit_at,melee.style,bool(hit.killed))
			visual_fx.burst(interior_hit_at,true,interior_hit_at-player.position,bool(hit.killed))
			return
	var hit_info: Dictionary = {}
	var struck: String = ZombieCombat.melee(world.state,pos,melee.direction,zombies.routes.clear_line,melee.damage,hit_info,melee.reach,reserved_on_floors(false))
	if struck.is_empty():
		var hunted: Dictionary = wildlife.hunt(pos,melee.direction,melee.reach,melee.damage,zombies.routes.clear_line)
		if hunted.is_empty(): return
		if hunted.killed:
			survival.nature.record_hunt(hunted.id,hunted.position,hunted.kind)
			survival.announce("Presa abatida. Acércate para recoger carne.")
		hit_info = hunted
	survival.wear_weapon()
	var at: Vector2 = hit_info.position
	var local_hit: Vector2 = presenter.origin.to_local(at)
	var hit_at = Vector3(local_hit.x,presenter.surface_height_at(at)+0.9,local_hit.y)
	ambience.combat_impact(hit_at,melee.style,bool(hit_info.killed))
	visual_fx.burst(hit_at,true,hit_at-player.position,bool(hit_info.killed))
	if not struck.is_empty(): zombies.react_to_hit(struck,bool(hit_info.killed),hit_at-player.position)

func update_view(snap: bool = true) -> void:
	if snap:
		camera.position = player.position+Vector3(13,15.5,13)
		camera.look_at(player.position+Vector3(0,0.5,0))
	if hud_clock<0.12 and not status.text.is_empty(): return
	var hour: float = global_sim.clock.hour()
	var weather: Vector3 = Conditions.weather_transition(world_seed,global_sim.clock.seconds)
	Conditions.apply_exterior(environment,sun,hour,int(weather.y),int(weather.x),weather.z)
	TropicalPilot.update_lamps(get_tree(),hour)
	TerrainVisual.update_surface_parameter("wetness",lerpf(Conditions.wetness(int(weather.x)),Conditions.wetness(int(weather.y)),weather.z))
	hud_clock = 0.0
	presenter.sync_incidents(global_sim.incidents.records)
	var _cell: Vector2i = WorldModel.cell_at(presenter.origin.to_world(Vector2(player.position.x,player.position.z)))
	var site: String = survival.gathering.nearby(humans.supplies,presenter.origin.to_world(Vector2(player.position.x,player.position.z)))
	var resource: Dictionary = survival.nature.nearby(presenter,presenter.origin.to_world(Vector2(player.position.x,player.position.z)),zombies.routes.clear_line)
	var natural_visible: bool = not resource.is_empty() and (site=="" or resource.kind=="carcass")
	resource_marker.visible = natural_visible
	if natural_visible:
		var p: Vector2 = resource.position
		var local_resource: Vector2 = presenter.origin.to_local(p)
		resource_marker.position = Vector3(local_resource.x,presenter.surface_height_at(p)+0.65,local_resource.y)
		resource_marker.text = str({"raw_meat":"Carne","wood":"Madera","herbs":"Hierbas"}[resource.item])+" · "+str(resource.remaining)
	var can_loot: bool = (not humans.supplies.entry_nearby(presenter.origin.to_world(Vector2(player.position.x,player.position.z))).is_empty() or site!="" or natural_visible) and health>0.0
	if touch.loot_available!=can_loot:
		touch.loot_available = can_loot
		if touch.enabled: touch.queue_redraw()
	survival_hud.refresh(survival,site,humans.supplies.stores.get(site,{}),survival.refuge.rest_bonus(humans.supplies,presenter.origin.to_world(Vector2(player.position.x,player.position.z))))
	survival_hud.refresh_noise(world.noise.player_signal())
	var map_position: Vector2 = presenter.origin.to_world(Vector2(player.position.x,player.position.z))
	survival_hud.refresh_map(map_position,Vector2(-sin(player.rotation.y),-cos(player.rotation.y)),presenter,survival.refuge.camps,survival.interiors.explored)
	var entrance_hint := ""
	var access: String = humans.supplies.entry_nearby(map_position,3.0)
	entrance_marker.visible = not access.is_empty() and not driving and health>0.0
	if entrance_marker.visible:
		var entrance_data: Dictionary = humans.supplies.active[access]
		var local_door: Vector2 = presenter.origin.to_local(entrance_data.get("threshold",entrance_data.position))
		var front: Vector2 = entrance_data.get("front",Vector2.ZERO)
		entrance_marker.position = Vector3(local_door.x+front.x*0.35,float(entrance_data.get("floor_y",player.position.y))+2.45,local_door.y+front.y*0.35)
		entrance_marker.text = "L · FORZAR" if survival.interiors.door(access)=="barred" else "E / G · ENTRAR"
		if global_sim.incidents.burning(access): entrance_marker.text = "INCENDIO"
	if not access.is_empty():
		if global_sim.incidents.burning(access):
			entrance_hint = " · Incendio: aléjate del humo"
		else:
			var landmark_name: String = ExplorationSites.label(humans.supplies.active[access].get("landmark",""))
			if landmark_name.is_empty(): landmark_name = InteriorTypes.LABELS[humans.supplies.active[access].interior_kind]
			entrance_hint = (" · L: forzar / E: entrar · " if survival.interiors.door(access)=="barred" else " · E / G: entrar · ")+landmark_name
			if survival.interiors.explored.has(access): entrance_hint += " · visitado"
			var owner_label: String = occupation_label(access)
			if not owner_label.is_empty(): entrance_hint += " · "+owner_label
			if global_sim.incidents.records.has(access): entrance_hint += " quemado"
			elif humans.supplies.active[access].get("history","") in ["evacuated","ransacked"]: entrance_hint += " · "+SiteHistory.label(humans.supplies.active[access].history)
	status.text = "Día %d · %02d:00" % [global_sim.clock.day(),int(global_sim.clock.hour())]+entrance_hint if health>0.0 else "Has muerto · Carga una partida o vuelve al menú."

func living_save(payload: Dictionary) -> bool:
	return SessionSnapshot.validate_living(payload)

func enter_death() -> void:
	if dead: return
	dead = true
	_clear_attack_input()
	queued_action = ""
	player.motion.reset()
	player.velocity = Vector3.ZERO
	touch.set_active(false)
	if capture.active: survival_hud.diagnostic_finished(capture.finish())
	survival_hud.hide()
	resource_marker.hide()
	entrance_marker.hide()
	status.hide()
	ambience.audio.set_paused(true)
	player_visual.set_frozen(true)
	visual_fx.freeze()
	for adapter in [zombies,human_visuals,wildlife]:
		adapter.process_mode = Node.PROCESS_MODE_DISABLED
	var has_save: bool = not save_store.load_valid(living_save).is_empty()
	death_screen.load_button.set_meta("available",has_save)
	death_screen.present(global_sim.clock.day(),int(global_sim.clock.hour()),has_save)

func on_death_action(action: String) -> void:
	if not dead or loading: return
	match action:
		"load":
			if not load_game():
				death_screen.failed("No se pudo cargar una partida válida.",false)
		"new":
			pending_session = {}
			loading = true
			call_deferred("reload_saved_scene")
		"menu":
			loading = true
			call_deferred("return_from_death")

func return_from_death() -> void:
	var error: Error = get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
	if error!=OK:
		loading = false
		death_screen.failed("No se pudo abrir el menú.",not save_store.load_valid(living_save).is_empty())

func combat_modal_open() -> bool:
	return survival_hud.bag.visible or (world_map!=null and world_map.visible)

func _clear_attack_input() -> void:
	desktop_fire_held = false
	desktop_fire_buffer = 0.0
	desktop_click_aim = Vector2.ZERO
	if is_instance_valid(touch): touch.clear_input()
	if melee.active():
		melee.cancel()
		if is_instance_valid(player_visual): player_visual.cancel_strike()

func clear_modal_input() -> void:
	_clear_attack_input()
	queued_action = ""
	player.motion.reset()
	player.velocity = Vector3.ZERO

func _on_bag_visibility() -> void:
	if survival_hud.bag.visible:
		if world_map!=null: world_map.hide()
		clear_modal_input()

func return_to_menu() -> void:
	if get_tree().change_scene_to_file("res://scenes/main_menu.tscn")!=OK:
		loading = false
		survival.announce("No se pudo abrir el menú. La partida actual se conserva.")

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_FOCUS_OUT: focus_lost = true
		NOTIFICATION_APPLICATION_FOCUS_IN: focus_lost = false
		NOTIFICATION_APPLICATION_PAUSED: application_paused = true
		NOTIFICATION_APPLICATION_RESUMED: application_paused = false
		_: return
	var suspended: bool = focus_lost or application_paused
	if suspended:
		_clear_attack_input()
		queued_action = ""
		if is_instance_valid(player):
			player.motion.reset()
			player.velocity = Vector3.ZERO
		if is_instance_valid(touch): touch.set_active(false)
		# A real-time capture interrupted by a focus change is not comparable.
		if capture.active and is_instance_valid(survival_hud):
			survival_hud.diagnostic_finished(capture.finish())
	if is_instance_valid(ambience) and is_instance_valid(ambience.audio):
		ambience.audio.set_paused(suspended or dead)
	if is_instance_valid(player_visual): player_visual.set_frozen(suspended or dead)

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:
		desktop_fire_held = false
	if dead or preparing or loading or focus_lost or application_paused or changing_interior or not is_instance_valid(survival_hud): return
	if not event is InputEventKey or not event.pressed or event.echo: return
	match event.physical_keycode:
		KEY_I:
			if world_map!=null: world_map.hide()
			survival_hud.toggle_bag()
			clear_modal_input()
			get_viewport().set_input_as_handled()
		KEY_M:
			if world_map!=null:
				var opening: bool = not world_map.visible
				survival_hud.bag.hide()
				world_map.visible = opening
				clear_modal_input()
				if opening: world_map.refresh(world_map.position_world,survival.refuge.camps)
				get_viewport().set_input_as_handled()
		KEY_ESCAPE:
			if combat_modal_open():
				survival_hud.bag.hide()
				if world_map!=null: world_map.hide()
				clear_modal_input()
				get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if mobile_controls or dead or preparing or loading or focus_lost or application_paused or driving or changing_interior or not is_instance_valid(survival_hud): return
	if survival_hud.bag.visible or (world_map!=null and world_map.visible): return
	if event is InputEventMouseButton and event.pressed and not is_instance_valid(interior) and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		exterior_zoom = clampf(exterior_zoom+(-1.5 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1.5),12.0,EXTERIOR_CAMERA_SIZE)
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
		var click: Vector3 = ScreenInput.pointer_direction(camera,event.position,player.position)
		desktop_click_aim = Vector2(click.x,click.z)
		desktop_fire_held = true
		desktop_fire_buffer = FIRE_BUFFER_SECONDS
		get_viewport().set_input_as_handled()

func _unhandled_key_input(event: InputEvent) -> void:
	if dead or preparing or loading or focus_lost or application_paused: return
	if not event is InputEventKey or not event.pressed or event.echo or changing_interior or combat_modal_open(): return
	match event.physical_keycode:
		KEY_E: queued_action = "loot"
		KEY_H: queued_action = "push_furniture" if is_instance_valid(interior) else "horn"
		KEY_G: queued_action = "leave_building" if is_instance_valid(interior) else "enter_building"
		KEY_J: queued_action = "door_toggle"
		KEY_K: queued_action = "door_bar"
		KEY_L: queued_action = "door_force"
		KEY_1: queued_action = "food"
		KEY_2: queued_action = "water"
		KEY_3: queued_action = "bandage"
		KEY_4: queued_action = "craft_bandage"
		KEY_5: queued_action = "craft_bat"
		KEY_R: queued_action = "claim_interior" if is_instance_valid(interior) else "upgrade"
		KEY_U:
			if is_instance_valid(interior): queued_action = "floor_up"
		KEY_N:
			if is_instance_valid(interior): queued_action = "floor_down"
		KEY_B:
			if is_instance_valid(interior): queued_action = "reinforce_interior"
		KEY_F2: queued_action = "save"
		KEY_F3: queued_action = "load"
		KEY_ESCAPE: queued_action = "menu"

func save_game(position_2d: Vector2) -> bool:
	if is_instance_valid(interior) or driving:
		survival.announce("Sal del interior o estaciona antes de guardar")
		return false
	if dead or health<=0.0: return false
	var payload: Dictionary = SessionSnapshot.capture(world,humans,global_sim,survival,position_2d)
	payload["wildlife_dead"] = wildlife.dead_ids.duplicate()
	var records: Dictionary = residency.sleeping.duplicate()
	if continuous_portal!=null: records.merge(Residency.collect(continuous_site,continuous_context(),humans),true)
	for site in continuous_parked: records.merge(Residency.collect(site,continuous_parked[site],humans),true)
	Residency.write_snapshot(payload,records)
	var ok: bool = save_store.write(payload,SessionSnapshot.validate_living)
	survival.announce("Partida guardada" if ok else "No se pudo guardar. La copia anterior se conserva.")
	return ok

func load_game() -> bool:
	if loading: return false
	var result: Dictionary = save_store.load_valid(living_save)
	if result.is_empty():
		survival.announce("No hay partida válida. El mundo actual se conserva.")
		return false
	var restored: Dictionary = SessionSnapshot.stage(result.payload,world.radius)
	if restored.is_empty(): return false
	restored["recovered"] = result.recovered
	pending_session = restored
	loading = true
	call_deferred("reload_saved_scene")
	return true

func reload_saved_scene() -> void:
	# Recreate visual and physical adapters rather than retain stale nodes.
	var error: Error = get_tree().reload_current_scene()
	if error!=OK:
		pending_session = {}
		loading = false
		if dead: death_screen.failed("No se pudo reiniciar la partida.",not save_store.load_valid(living_save).is_empty())
		else: survival.announce("No se pudo recargar la escena.")
