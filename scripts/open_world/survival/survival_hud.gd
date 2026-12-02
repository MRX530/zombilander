extends Control
signal action_requested(action: String)
var summary: Label
var context_label: Label
var bag: VBoxContainer
var bag_label: Label

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var root = VBoxContainer.new()
	root.position = Vector2(16,44)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	summary = Label.new()
	root.add_child(summary)
	context_label = Label.new()
	root.add_child(context_label)
	var toggle = Button.new()
	toggle.text = "Mochila / I"
	toggle.pressed.connect(toggle_bag)
	root.add_child(toggle)
	bag = VBoxContainer.new()
	var scroll = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(280,340)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	scroll.add_child(bag)
	bag.visibility_changed.connect(func(): scroll.visible = bag.visible)
	bag.visible = false
	scroll.visible = false
	bag_label = Label.new()
	bag.add_child(bag_label)
	for item in [["Correr (táctil)","run"],["Descansar (táctil)","rest"],["Recoger / E","loot"],["Comer / 1","food"],["Beber / 2","water"],["Curar / 3","bandage"],["Fabricar venda / 4","craft_bandage"],["Reforzar bate / 5","craft_bat"],["Crear o mejorar refugio / R","upgrade"],["Guardar / F2","save"],["Cargar / F3","load"],["Salir sin guardar / Esc","menu"]]:
		var button = Button.new()
		button.text = item[0]
		button.custom_minimum_size.y = 40
		var action: String = item[1]
		button.pressed.connect(func() -> void: action_requested.emit(action))
		bag.add_child(button)

func toggle_bag() -> void:
	bag.visible = not bag.visible

func refresh(model: RefCounted,site: String,stock: Dictionary,rest_bonus: float) -> void:
	var n = model.needs
	var inv = model.inventory
	summary.text = "Hambre %d | Sed %d | Fatiga %d | Energía %d" % [int(n.hunger),int(n.thirst),int(n.fatigue),int(n.stamina)]
	var detail: String = "Acércate a un edificio para recoger recursos."
	if site!="":
		detail = "E: recoger | R: refugio | Comida %d Agua %d Madera %d Chatarra %d Tela %d" % [int(stock.get("food",0)),int(stock.get("water",0)),int(stock.get("wood",0)),int(stock.get("scrap",0)),int(stock.get("cloth",0))]
	if rest_bonus>0.0: detail += " | Mantén T para descansar"
	if model.feedback_time>0.0: detail = model.feedback
	context_label.text = detail
	if bag.visible:
		bag_label.text = "Peso %.1f / %.1f kg\nComida %d | Agua %d | Vendas %d\nMadera %d | Chatarra %d | Tela %d\nBate: %s" % [inv.weight(),inv.capacity,inv.count("food"),inv.count("water"),inv.count("bandage"),inv.count("wood"),inv.count("scrap"),inv.count("cloth"),"reforzado" if inv.count("reinforced_bat")>0 else "básico"]
