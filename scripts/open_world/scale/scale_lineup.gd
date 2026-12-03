extends Node3D

const Assembly = preload("res://scripts/open_world/scale/scale_assembly.gd")
const SPEC = preload("res://resources/open_world/scale_v3.tres")
# Same azimuth and pitch as the exterior camera in exploration.gd.
const CAMERA_OFFSET := Vector3(13,18,13)
const ROW := Vector3(0.7071068,0,-0.7071068)
const FRONT := Vector3(0.7071068,0,0.7071068)
const NAMES := {"player":"Jugador","door":"Puerta","auto":"Auto","camioneta":"Camioneta","guagua":"Guagua",
	"house":"Casa","shop":"Colmado","warehouse":"Almacén","tree":"Árbol","fence":"Valla",
	"clinic":"Clínica","school":"Escuela","church":"Iglesia"}
const GROUPS := [
	["player","door","auto","camioneta","guagua","house","warehouse","tree","fence"],
	["player","door","fence","auto","camioneta","guagua"],
	["house","shop","warehouse","clinic","school","church"]
]
const FILES := ["escala-general.png","escala-vehiculos.png","escala-edificios.png"]
const TITLES := ["Línea de escala","Personas, accesos y transporte","Edificios y puntos de referencia"]
var camera: Camera3D
var line: Node3D
var title: Label
var index: int = 0

func _ready() -> void:
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	add_child(camera)
	camera.current = true
	var sunlight := DirectionalLight3D.new()
	sunlight.rotation_degrees = Vector3(-58,-34,0)
	sunlight.light_energy = 1.25
	sunlight.shadow_enabled = true
	add_child(sunlight)
	var backdrop := WorldEnvironment.new()
	var setting := Environment.new()
	setting.background_mode = Environment.BG_COLOR
	setting.background_color = Color("#1e2a29")
	setting.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	setting.ambient_light_color = Color("#d6ded2")
	setting.ambient_light_energy = 0.55
	backdrop.environment = setting
	add_child(backdrop)
	var canvas := CanvasLayer.new()
	add_child(canvas)
	title = Label.new()
	title.position = Vector2(26,16)
	title.add_theme_font_size_override("font_size",30)
	title.add_theme_color_override("font_color",Color("#e5e7d6"))
	canvas.add_child(title)
	choose(0)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--scale-capture="):
			export_views.call_deferred(arg.trim_prefix("--scale-capture="))
			return

func choose(selection: int) -> void:
	index = selection
	if is_instance_valid(line):
		remove_child(line)
		line.queue_free()
	line = Node3D.new()
	add_child(line)
	title.text = "ZOMBILANDER  /  "+TITLES[index]
	var width := 0.0
	var largest := 0.0
	var tallest := 0.0
	for key in GROUPS[index]:
		var size: Vector3 = SPEC.dimensions(key)
		var span := (size.x+size.z)*0.7071068
		var sample := Assembly.new()
		line.add_child(sample)
		sample.setup(SPEC,key)
		sample.position = ROW*(width+span*0.5)
		var annotation := label(NAMES[key]+"\n%.2f m" % size.y,Color("#ece5c9"),[0.028,0.016,0.054][index],38)
		annotation.position = sample.position+FRONT*(span*0.48+1.4)+Vector3.UP*0.21
		line.add_child(annotation)
		width += span+(1.8 if index==1 else 2.7)
		if key=="player": width += 1.8
		largest = maxf(largest,span)
		tallest = maxf(tallest,size.y)
	var ruler_margin := 6.0 if index==2 else 2.7
	var curb := MeshInstance3D.new()
	var floor_mesh := BoxMesh.new()
	floor_mesh.size = Vector3(width+7.0,0.22,largest+ruler_margin*2.0+4.5)
	curb.mesh = floor_mesh
	var ground := StandardMaterial3D.new()
	ground.albedo_color = Color("#445453")
	ground.roughness = 0.95
	curb.material_override = ground
	curb.rotation.y = PI*0.25
	curb.position = ROW*(width*0.5-0.65)+Vector3.DOWN*0.11
	line.add_child(curb)
	var ruler_at := FRONT*(largest*0.5+ruler_margin)
	for mark in range(ceili(width)+1):
		var major := mark%5==0
		var tick := MeshInstance3D.new()
		var mark_mesh := BoxMesh.new()
		mark_mesh.size = Vector3(0.045,0.018,0.55 if major else 0.29)
		tick.mesh = mark_mesh
		var bright: StandardMaterial3D = StandardMaterial3D.new() if mark==0 else line.get_meta("ruler_color")
		if mark==0:
			bright.albedo_color = Color("#dbb675")
			bright.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			line.set_meta("ruler_color",bright)
		tick.material_override = bright
		tick.rotation.y = PI*0.25
		tick.position = ROW*mark+ruler_at+Vector3.UP*0.03
		line.add_child(tick)
		if major:
			var legend := label("%d m" % mark,Color("#e0bb76"),[0.028,0.014,0.045][index],30)
			legend.position = tick.position+FRONT*0.81
			line.add_child(legend)
	var center := ROW*(width*0.5-0.6)+FRONT*1.0+Vector3.UP*(tallest*0.32)
	var viewport_size := get_viewport().get_visible_rect().size
	var aspect := viewport_size.x/maxf(viewport_size.y,1.0)
	camera.size = maxf((width+6.0)/maxf(aspect,1.0),largest*0.57+tallest*0.80+6.2)
	camera.position = center+CAMERA_OFFSET.normalized()*maxf(width+15.0,45.0)
	camera.look_at(center)
	get_viewport().msaa_3d = Viewport.MSAA_2X

func label(text_value: String,tint: Color,scale_value: float,font_value: int) -> Label3D:
	var lettering := Label3D.new()
	lettering.text = text_value
	lettering.modulate = tint
	lettering.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lettering.no_depth_test = true
	lettering.font_size = font_value
	lettering.outline_size = 8
	lettering.pixel_size = scale_value
	return lettering

func export_views(target: String) -> void:
	if DisplayServer.get_name()=="headless":
		get_tree().quit(2)
		return
	for i in range(GROUPS.size()):
		choose(i)
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var result := get_viewport().get_texture().get_image().save_png(target.path_join(FILES[i]))
		if result!=OK:
			push_error("Could not save scale view "+FILES[i])
			get_tree().quit(2)
			return
	get_tree().quit()

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo: return
	if event.physical_keycode in [KEY_1,KEY_2,KEY_3]:
		choose(event.physical_keycode-KEY_1)
