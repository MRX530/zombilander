extends RefCounted
const Pilot = preload("res://scripts/open_world/generation/pilot_town.gd")
const Grid = preload("res://scripts/open_world/core/chunk_coordinates.gd")
const Zone = preload("res://scripts/open_world/generation/zone_definition.gd")
const ID: String = "finite_v2"
const TOWN_ID: String = "finite_v3"
var layout_id: String = ID
const DEFAULT_SIZE: int = 64
const POPULATION_REVISION: int = 2
var population_revision: int = POPULATION_REVISION
const MIN_SIZE: int = 12
const MAX_SIZE: int = 128
const ZONE_GRID := Vector2i(4,3)
var bounds: Rect2i
var phase: float
var zones: Array[Zone]

func _init(seed_value: int,size: int = DEFAULT_SIZE) -> void:
	var count := clampi(size,MIN_SIZE,MAX_SIZE)
	var corner := -floori(count/2.0)
	bounds = Rect2i(corner,corner,count,count)
	phase = float(posmod(hash(seed_value),360))*PI/180.0
	zones = [
		Zone.new("montana","Sierra del Cibao","bosque",Color("#394f39"),2,0.30,"house",2,2,false,1),
		Zone.new("cuarentena","Cordón de cuarentena","ruinas",Color("#69645b"),5,0.78,"house,warehouse",8,4,false,1),
		Zone.new("clinica","Distrito de la clínica","urbano",Color("#8f9380"),4,1.32,"house,shop",6,5,true,2),
		Zone.new("puerto","Puerto de San Telmo","industrial",Color("#626d73"),4,1.35,"warehouse,shop",6,4,true,2),
		Zone.new("pastos","Fincas de la Vega","pasto",Color("#85854b"),1,0.35,"house",1,2,true,1),
		Zone.new("pueblo","Pueblo de Las Palmas","pueblo",Color("#807857"),2,1.05,"house,shop",3,3,true,3),
		Zone.new("barrio","Barrio Los Almendros","urbano",Color("#938375"),4,1.50,"house,shop",6,3,true,4),
		Zone.new("colmados","Corredor de colmados","comercial",Color("#91734c"),3,1.18,"shop,house",5,4,true,3),
		Zone.new("cana","Batey La Esperanza","cañaveral",Color("#93864a"),2,0.48,"house,warehouse",2,2,true,1),
		Zone.new("carretera","Autopista del Sur","carretera",Color("#76776c"),3,0.53,"shop,warehouse",4,3,false,1),
		Zone.new("periferia","Los Cocos","periferia",Color("#707451"),3,0.90,"house",4,3,true,2),
		Zone.new("costa","Costa de Bahía Clara","costa",Color("#a3976d"),2,0.44,"house,shop",2,2,true,1)
	]

func contains(cell: Vector2i) -> bool:
	return bounds.has_point(cell)

func zone_coordinate(at: Vector2) -> Vector2:
	var offset := (at/Grid.CHUNK_SIZE-Vector2(bounds.position))/Vector2(bounds.size)
	var warp := Vector2(sin(offset.y*TAU+phase),sin(offset.x*TAU-phase))*0.041
	return (offset+warp)*Vector2(ZONE_GRID)

func zone_index(at: Vector2) -> int:
	if layout_id==TOWN_ID and Pilot.AREA.has_point(Grid.cell_at(at)): return 5
	var coord := zone_coordinate(at).floor().clamp(Vector2.ZERO,Vector2(ZONE_GRID-Vector2i.ONE))
	return int(coord.y)*ZONE_GRID.x+int(coord.x)

func zone_at(at: Vector2) -> Zone:
	return zones[zone_index(at)]

func tint_at(at: Vector2) -> Color:
	var point := zone_coordinate(at)-Vector2(0.5,0.5)
	var lo := Vector2i(point.floor())
	var frac := point-point.floor()
	var blend := Vector2(smoothstep(0.2,0.8,frac.x),smoothstep(0.2,0.8,frac.y))
	return tint_for(lo).lerp(tint_for(lo+Vector2i.RIGHT),blend.x).lerp(
		tint_for(lo+Vector2i.DOWN).lerp(tint_for(lo+Vector2i.ONE),blend.x),blend.y)

func tint_for(cell: Vector2i) -> Color:
	var clamped := cell.clamp(Vector2i.ZERO,ZONE_GRID-Vector2i.ONE)
	return zones[clamped.y*ZONE_GRID.x+clamped.x].tint
