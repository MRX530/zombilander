extends RefCounted
## Data-only hibernation for the two authored homes. Authoritative HP and identity
## stay in the existing population records. Never persist Nodes or stale paths.
const Grid = preload("res://scripts/open_world/core/chunk_coordinates.gd")
const Stairs = preload("res://scripts/open_world/survival/continuous_stairs.gd")
const KEY = "continuous_residency"
const Layout = preload("res://scripts/open_world/generation/settlement_layout.gd")
const Profile = preload("res://scripts/open_world/generation/finite_world.gd")
const SITES = ["building:-1:0:3","building:-1:0:0","building:-2:0:0"]
const VERTICAL_SITES = ["building:-1:0:3","building:-2:0:0"]
const DISTANCE: float = 26.0
const Z_FIELDS = ["facing","last_seen","memory","mode","search_cursor","search_bias","search_goal","wait","last_player"]
const H_FIELDS = ["facing","goal","mode","resource","slot","elapsed","looted","resident","home","visited_upper","no_supply"]
var sleeping: Dictionary = {}

static func regional_lot(site:String,seed_value:int,profile:Profile=null)->Dictionary:
	var parts:PackedStringArray=site.split(":")
	if parts.size()!=4 or parts[0]!="building":return {}
	for i in range(1,4):
		if not parts[i].is_valid_int():return {}
	var cell:=Vector2i(int(parts[1]),int(parts[2]))
	if profile==null:
		profile=Profile.new(seed_value,Profile.DEFAULT_SIZE)
		profile.layout_id=Profile.TOWN_ID
	if not profile.contains(cell):return {}
	var layout:=Layout.new(seed_value,profile)
	for lot in layout.describe(cell):
		if lot.id==site and lot.kind=="house" and not lot.get("scale_v3",false):return lot
	return {}

static func regional_site(site:String,seed_value:int)->bool:
	return not regional_lot(site,seed_value).is_empty()

static func valid(r,seed_value: int,profile:Profile=null) -> bool:
	if not r is Dictionary or seed_value!=194 or not r.get("site") is String: return false
	var lot:Dictionary={}
	if r.site not in SITES:
		lot=regional_lot(r.site,seed_value,profile)
		if lot.is_empty():return false
	if not r.get("human") is bool or not r.get("cell") is Vector2i or not r.get("floor") is int or r.floor not in [0,1]: return false
	if r.floor==1 and r.site not in VERTICAL_SITES: return false
	if not r.get("position") is Vector2 or not r.position.is_finite() or absf(r.position.x)>5.0 or absf(r.position.y)>6.5: return false
	if not lot.is_empty():
		var size:Vector2=lot.footprint
		if absf(lot.facing.x)>.5:size=Vector2(size.y,size.x)
		if absf(r.position.x)>size.x*.5 or r.position.y< -size.y*.5 or r.position.y>size.y*.5+1.80:return false
		# The backing actor may belong to the door-adjacent chunk.
		var cell:Vector2i=lot.cell
		if absi(r.cell.x-cell.x)>1 or absi(r.cell.y-cell.y)>1:return false
	if not r.get("state") is Dictionary or not r.get("ramp") is bool: return false
	if r.ramp and (r.site not in VERTICAL_SITES or absf(r.position.x-Stairs.X)>0.10 or r.position.y< -2.31 or r.position.y>3.36): return false
	if not (r.get("height") is float or r.get("height") is int) or not is_finite(float(r.height)) or float(r.height)<-1.0 or float(r.height)>Stairs.RISE+0.01: return false
	for k in r.state:
		if k not in (H_FIELDS if r.human else Z_FIELDS): return false
		var v = r.state[k]
		if k in ["facing","last_seen","search_goal","goal","home"]:
			if not v is Vector2 or not v.is_finite() or v.length()>100.0: return false
		elif k in ["last_player","looted","resident","visited_upper","no_supply"]:
			if not v is bool: return false
		elif k in ["mode","resource","slot"]:
			if not v is String or v.length()>100: return false
		elif not (v is float or v is int) or not is_finite(float(v)) or absf(float(v))>1000000.0: return false
	return true

static func valid_roster(records: Dictionary) -> bool:
	# The doorway admits at most three zombies and two humans per property.
	# Keep separate floor caps as well as a single stair traveller.
	var counts: Dictionary = {}
	for r in records.values():
		var key: String = r.site+":"+str(r.human)
		counts[key] = int(counts.get(key,0))+1
		if counts[key]>(2 if r.human else 3): return false
		if r.ramp:
			var stair: String = r.site+":ramp"
			if counts.has(stair): return false
			counts[stair] = 1
	return true

static func collect(site: String,context: Dictionary,humans) -> Dictionary:
	var result: Dictionary = {}
	if context.get("portal")==null: return result
	var encounters: Array = [context.portal.encounter]
	if context.get("vertical")!=null: encounters.append(context.upper_encounter)
	for floor_id in range(encounters.size()):
		for human in [false,true]:
			var roster = encounters[floor_id].survivors if human else encounters[floor_id]
			for id in roster.members:
				var m: Dictionary = roster.members[id]
				var cell: Vector2i = m.get("cell",Vector2i(-1,0))
				if human:
					if humans.active.has(id): cell = Grid.cell_at(humans.active[id].position)
					else:
						for key in humans.dormant:
							if humans.dormant[key].has(id): cell = key; break
				var state: Dictionary = {}
				for key in (H_FIELDS if human else Z_FIELDS):
					if m.has(key): state[key] = m[key]
				var vertical = context.get("vertical")
				var ramp: bool = vertical!=null and vertical.trip.get("id","")==id and vertical.trip.get("phase","")=="ramp"
				var height: float = float(vertical.trip.height) if ramp else (Stairs.RISE if floor_id==1 else context.portal.height_at(m.position))
				result[id] = {"site":site,"human":human,"cell":cell,"floor":floor_id,"position":m.position,"state":state,"ramp":ramp,"height":height}
	return result

static func actor_at(world,humans,id: String,r: Dictionary) -> Dictionary:
	if r.human:
		return humans.active.get(id,humans.dormant.get(r.cell,{}).get(id,{}))
	if world.active.has(r.cell): return world.active[r.cell].zombies.get(id,{})
	return world.changed.get(r.cell,{}).get(id,{})

func suspend(site: String,context: Dictionary,world,humans) -> void:
	var records: Dictionary = collect(site,context,humans)
	for id in records:
		var r: Dictionary = records[id]
		var actor: Dictionary = actor_at(world,humans,id,r)
		if actor.is_empty(): continue
		actor[KEY] = r.duplicate(true)
		sleeping[id] = r
		if not r.human and world.active.has(r.cell): world.dirty[r.cell] = true

func add_reserved(result: Dictionary,human: bool) -> void:
	for id in sleeping:
		if sleeping[id].human==human: result[id] = true

func has_site(site: String) -> bool:
	for r in sleeping.values():
		if r.site==site: return true
	return false

func needs_upper(site: String) -> bool:
	for r in sleeping.values():
		if r.site==site and (r.floor==1 or r.ramp): return true
	return false

func resume(site: String,context: Dictionary,world,humans) -> int:
	var restored: int = 0
	for id in sleeping.keys():
		var r: Dictionary = sleeping[id]
		if r.site!=site: continue
		if r.human and not humans.active.has(id): continue
		if not r.human:
			if not world.active.has(r.cell): continue
			if not world.active[r.cell].zombies.has(id):
				sleeping.erase(id)
				continue
		var actor: Dictionary = actor_at(world,humans,id,r)
		if actor.is_empty(): continue
		var vertical = context.get("vertical")
		if (r.floor==1 or r.ramp) and vertical==null: continue
		var encounter = context.portal.encounter if r.floor==0 else context.upper_encounter
		var room = context.room if r.floor==0 else context.upper
		var roster = encounter.survivors if r.human else encounter
		var at: Vector2 = r.position
		if r.ramp and not vertical.trip.is_empty(): continue
		var attached: String = roster.attach(humans,room,id,at,r.state.get("resident",false)) if r.human else roster.attach_at(world,room,r.cell,id,at)
		if attached.is_empty(): continue
		var m: Dictionary = roster.members[id]
		m.merge(r.state,true)
		m.windup = 0.0
		m.cooldown = 0.55
		if r.ramp:
			m["vertical_managed"] = true
			vertical.trip = {"id":id,"human":r.human,"floor":r.floor,"phase":"ramp","path":PackedVector2Array(),"cursor":0,"stalled":0.0,"height":r.height,"replan":0.0}
			m.node.reparent(context.stairs,true)
			m.node.position = context.stairs.to_local(context.room.to_global(Vector3(at.x,r.height,at.y)))
		if not r.human: m.node.target_position = m.node.position
		actor.erase(KEY)
		sleeping.erase(id)
		restored+=1
	return restored

static func write_snapshot(payload: Dictionary,records: Dictionary) -> void:
	for id in records:
		var r: Dictionary = records[id]
		var actor: Dictionary = payload.humans.active.get(id,payload.humans.dormant.get(r.cell,{}).get(id,{})) if r.human else payload.world.populations.get(r.cell,{}).get(id,{})
		if not actor.is_empty(): actor[KEY] = r.duplicate(true)
