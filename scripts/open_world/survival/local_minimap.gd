extends Control
## North-up schematic map of streamed terrain only. No omniscient NPC/enemy
## radar, no new discovery/save state, no secondary 3D viewport.
const Sites = preload("res://scripts/open_world/generation/exploration_sites.gd")
const Grid = preload("res://scripts/open_world/core/chunk_coordinates.gd")
const RADIUS: float = 42.0
var center: Vector2
var heading: Vector2 = Vector2.UP
var roads: Array[PackedVector2Array] = []
var buildings: Array[Dictionary] = []
var shelters: Array[Vector2] = []
var discoveries: Array[Vector2] = []
var indoors: bool = false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	custom_minimum_size = Vector2(168,168)

func refresh(at: Vector2,facing: Vector2,presenter,camps: Dictionary,explored: Dictionary = {}) -> void:
	indoors = false
	center = at
	heading = facing.normalized() if facing.length_squared()>0.01 else heading
	roads.clear()
	buildings.clear()
	shelters.clear()
	discoveries.clear()
	var region = Rect2(at-Vector2.ONE*RADIUS,Vector2.ONE*RADIUS*2.0)
	for cell in presenter.presented:
		if not presenter.world.active.has(cell): continue
		var origin: Vector2 = Vector2(cell)*Grid.CHUNK_SIZE
		if not region.intersects(Rect2(origin,Vector2.ONE*Grid.CHUNK_SIZE)): continue
		for route in presenter.roads.describe(cell).routes:
			var points = PackedVector2Array()
			var axis: int = route.axis
			var corridor: int = floori(float(cell.x if axis==0 else cell.y)/4.0)
			for i in range(9):
				var along: float = (origin.y if axis==0 else origin.x)+float(i)*Grid.CHUNK_SIZE/8.0
				var cross: float = presenter.roads.centerline(axis,corridor,along)
				points.append(Vector2(cross,along) if axis==0 else Vector2(along,cross))
			roads.append(points)
		for building in presenter.world.active[cell].buildings:
			if not region.has_point(building.position): continue
			buildings.append({"position":building.position,"footprint":building.footprint,"kind":building.kind})
			if camps.has(building.id): shelters.append(building.position)
			elif explored.has(building.id) and not Sites.key(building).is_empty(): discoveries.append(building.position)
	queue_redraw()

func set_indoor() -> void:
	indoors = true
	queue_redraw()

func project(p: Vector2) -> Vector2:
	return size*0.5+(p-center)*minf(size.x,size.y)/(2.0*RADIUS)

func _draw() -> void:
	if size.x<1.0 or size.y<1.0: return
	draw_rect(Rect2(Vector2.ZERO,size),Color("#202a23"))
	if indoors:
		draw_string(ThemeDB.fallback_font,Vector2(12,size.y*0.5),"INTERIOR",HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color("#c7c8ad"))
		return
	var scale_value: float = minf(size.x,size.y)/(2.0*RADIUS)
	for i in range(-4,5):
		var x: float = float(i)*10.0*scale_value
		draw_line(Vector2(size.x*0.5+x,0),Vector2(size.x*0.5+x,size.y),Color(0.48,0.53,0.41,0.10),1.0)
		draw_line(Vector2(0,size.y*0.5+x),Vector2(size.x,size.y*0.5+x),Color(0.48,0.53,0.41,0.10),1.0)
	for route in roads:
		var points = PackedVector2Array()
		for p in route: points.append(project(p))
		if points.size()>1:
			draw_polyline(points,Color("#4f554a"),6.0*scale_value,true)
			draw_polyline(points,Color("#8c8d7b"),4.3*scale_value,true)
	for building in buildings:
		var extent: Vector2 = building.footprint*scale_value
		var rect = Rect2(project(building.position)-extent*0.5,extent)
		draw_rect(rect,Color("#92876e") if building.kind=="house" else Color("#b7a48a"))
		draw_rect(rect,Color("#41443a"),false,1.0)
	for p in discoveries:
		var point: Vector2 = project(p)
		draw_rect(Rect2(point-Vector2(2.5,2.5),Vector2(5,5)),Color("#d0b97f"),false,1.0)
	for p in shelters: draw_circle(project(p),3.5,Color("#9bd2a0"))
	var at: Vector2 = size*0.5
	var side = Vector2(-heading.y,heading.x)
	draw_circle(at,7.0,Color(0.05,0.08,0.06,0.85))
	draw_colored_polygon(PackedVector2Array([at+heading*8.0,at-heading*4.5+side*4.5,at-heading*2.0,at-heading*4.5-side*4.5]),Color("#f5e7ad"))
	draw_rect(Rect2(Vector2.ZERO,size),Color("#777c61"),false,2.0)
	draw_string(ThemeDB.fallback_font,Vector2(size.x*0.5-5,14),"N",HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("#e2dfc8"))
