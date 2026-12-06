extends Control
const Grid = preload("res://scripts/open_world/core/chunk_coordinates.gd")
const World = preload("res://scripts/open_world/chunk_world.gd")
const Sites = preload("res://scripts/open_world/survivors/supply_sites.gd")
var world: World
var position_world: Vector2
var refuges: Array[Vector2] = []

func refresh(at: Vector2,camps: Dictionary) -> void:
	position_world = at
	refuges.clear()
	for id in camps:
		var parts: PackedStringArray = id.split(":")
		if parts.size()!=4 or parts[0]!="building": continue
		var cell := Vector2i(parts[1].to_int(),parts[2].to_int())
		for building in world.generate(cell).get("buildings",[]):
			if building.id==id: refuges.append(Sites.entrance(building))
	queue_redraw()

func coordinates(at: Vector2,area: Rect2) -> Vector2:
	var bounds := world.profile.bounds
	return area.position+(at/Grid.CHUNK_SIZE-Vector2(bounds.position))/Vector2(bounds.size)*area.size

func _draw() -> void:
	if world==null: return
	var panel := Rect2(Vector2.ZERO,size).grow(-26)
	var side := minf(panel.size.y-76,panel.size.x-36)
	if side<=0: return
	draw_rect(panel,Color("#182521"))
	var area := Rect2(Vector2((size.x-side)*0.5,panel.position.y+48),Vector2.ONE*side)
	var bounds := world.profile.bounds
	var tile := area.size/Vector2(bounds.size)
	for x in range(bounds.position.x,bounds.end.x):
		for y in range(bounds.position.y,bounds.end.y):
			var at := Vector2(x,y)
			var map_zone := world.profile.zone_index((at+Vector2(0.5,0.5))*Grid.CHUNK_SIZE)
			var tint: Color = world.profile.zones[map_zone].tint if world.discovered.has(map_zone) else Color("#273631")
			draw_rect(Rect2(coordinates(at*Grid.CHUNK_SIZE,area),tile+Vector2(0.3,0.3)),tint)
	draw_rect(area,Color("#b2b199"),false,2)
	for at in refuges: draw_circle(coordinates(at,area),4,Color("#a9f0b1"))
	draw_circle(coordinates(position_world,area),5,Color("#fff0bb"))
	var zone = world.profile.zone_at(position_world)
	draw_string(ThemeDB.fallback_font,Vector2(panel.position.x+18,panel.position.y+31),
		"%s  ·  Peligro %d/5" % [zone.label,zone.danger],HORIZONTAL_ALIGNMENT_LEFT,-1,20,Color("#fff0ce"))
	draw_string(ThemeDB.fallback_font,Vector2(area.position.x,area.end.y+20),
		"M / Esc: cerrar     ·     Verde: refugio     ·     Crema: jugador",HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color("#e1e3c6"))
