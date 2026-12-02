extends Node3D
## Independent experimental scene composition root; main remains the arena.
const WorldModel = preload("res://scripts/open_world/chunk_world.gd")
const Presenter = preload("res://scripts/open_world/terrain/chunk_presenter.gd")
const Explorer = preload("res://scripts/open_world/exploration_player.gd")
@export var world_seed: int = 194
var world: WorldModel
var presenter: Presenter
var player: Explorer
var camera: Camera3D
var status: Label

func _ready() -> void:
	var radius: int = 1 if OS.has_feature("mobile") else 2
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
	player.move_input(direction,Input.is_physical_key_pressed(KEY_SHIFT),delta)
	update_view()

func update_view() -> void:
	camera.position = player.position+Vector3(13,18,13)
	camera.look_at(player.position+Vector3(0,0.5,0))
	var cell: Vector2i = WorldModel.cell_at(presenter.origin.to_world(Vector2(player.position.x,player.position.z)))
	status.text = "Exploración experimental | Chunk %s | Activos %d | Cola %d | WASD / Shift" % [str(cell),presenter.presented.size(),presenter.queue.pending.size()]
