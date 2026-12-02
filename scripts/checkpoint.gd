extends RefCounted
const VERSION = 1
const DEFAULT_PATH = "user://checkpoint.cfg"
const Arena = preload("res://scripts/arena.gd")
const Factions = preload("res://scripts/factions.gd")
const Armory = preload("res://scripts/armory.gd")
const Traits = preload("res://scripts/npc_traits.gd")
const Survival = preload("res://scripts/survival.gd")
const Defenses = preload("res://scripts/defenses.gd")
const District = preload("res://scripts/district.gd")

static func point(value) -> bool:
	if not value is Vector3:
		return false
	return value.is_finite() and absf(value.x)<=Arena.LIMIT+0.1 and absf(value.z)<=Arena.LIMIT+0.1 and absf(value.y)<5.0

static func number(value, low: float, high: float) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value)>=low and float(value)<=high

static func valid(data: Dictionary) -> bool:
	if data.get("version",0)!=VERSION:
		return false
	for key in ["wave","wood","metal","kills","house_level","bat_level","bosses","seed","difficulty","remaining","hp","house_hp","stamina","position","reputation","traded","policy","members","traps","pickups"]:
		if not data.has(key):
			return false
	for key in ["wave","wood","metal","kills","house_level","bat_level","bosses","seed","difficulty","traded","policy"]:
		if not data[key] is int:
			return false
	if not number(data.wave,1,100000) or not number(data.difficulty,0,2) or not number(data.policy,0,5) or not number(data.traded,0,data.wave) or not number(data.seed,0,4294967295.0):
		return false
	for key in ["wood","metal","kills","house_level","bat_level","bosses"]:
		if not number(data[key],0,10000000):
			return false
	if not number(data.hp,0.001,100) or not number(data.house_hp,0.001,150+45.0*data.house_level) or not number(data.stamina,0,100) or not number(data.remaining,0.001,90) or not point(data.position):
		return false
	if not data.reputation is Array or data.reputation.size()!=3:
		return false
	for score in data.reputation:
		if not score is int or not number(score,-100,100):
			return false
	if not data.members is Array or data.members.size()>4 or not data.traps is Array or data.traps.size()>8 or not data.pickups is Array or data.pickups.size()>76:
		return false
	for m in data.members:
		if not m is Dictionary or not point(m.get("p")) or not number(m.get("hp"),0,100) or not number(m.get("morale"),0,100) or not m.get("faction") is int or not number(m.faction,-1,2):
			return false
		if m.has("personality") and not Traits.valid(m.personality):
			return false
	if data.has("rally") and not point(data.rally):
		return false
	for trap in data.traps:
		if not trap is Dictionary or not point(trap.get("p")) or not trap.get("charges") is int or not number(trap.charges,1,3):
			return false
	for item in data.pickups:
		if not item is Dictionary or not point(item.get("p")) or not item.get("metal") is bool or not item.get("loot") is bool:
			return false
	if data.has("faction_world") and (not Factions.valid_snapshot(data.faction_world) or data.faction_world.day>data.wave):
		return false
	if data.has("survival") and not Survival.valid_snapshot(data.survival): return false
	if data.has("defenses") and not Defenses.valid_snapshot(data.defenses): return false
	if data.has("district") and (not District.valid_snapshot(data.district) or data.district.day!=data.wave): return false
	for item in data.pickups:
		if item.has("supply") and item.supply!="" and not item.supply in Survival.ITEMS: return false
	if data.has("armory") and not Armory.valid_snapshot(data.armory):
		return false
	return true

static func capture(game) -> Dictionary:
	var members: Array = []
	for m in game.companions.members:
		members.append({"p":m["node"].position,"hp":m["hp"],"morale":m["morale"],"faction":m["faction"],"personality":{"loyalty":m["loyalty"],"experience":m["experience"],"fatigue":m["fatigue"]}})
	var traps: Array = []
	for trap in game.traps:
		traps.append({"p":trap["node"].position,"charges":trap["charges"]})
	var pickups: Array = []
	for item in game.pickups:
		pickups.append({"p":item["node"].position,"metal":item["metal"],"loot":item["loot"],"supply":item.get("supply","")})
	return {"version":VERSION,"wave":game.wave,"difficulty":game.difficulty,"wood":game.wood,"metal":game.metal,
		"kills":game.kills,"house_level":game.house_level,"bat_level":game.bat_level,"bosses":game.bosses_defeated,
		"hp":game.player_hp,"house_hp":game.house_hp,"remaining":game.remaining,"stamina":game.stamina,
		"position":game.player.position,"seed":game.wave_seed,"reputation":game.factions.reputation.duplicate(),
		"traded":game.factions.traded_wave,"faction_world":game.factions.snapshot(),"armory":game.armory.snapshot(),"survival":game.survival.snapshot(),"defenses":game.defenses.snapshot(),"district":game.district.snapshot(),"policy":game.companions.policy,"rally":game.companions.rally,"members":members,"traps":traps,"pickups":pickups}

static func read_candidate(path: String) -> Dictionary:
	var config = ConfigFile.new()
	if config.load(path)!=OK:
		return {}
	var data = config.get_value("checkpoint","state",{})
	return data if data is Dictionary and valid(data) else {}

static func read(path: String = DEFAULT_PATH) -> Dictionary:
	var primary = read_candidate(path)
	return primary if not primary.is_empty() else read_candidate(path+".bak")

static func write(data: Dictionary, path: String = DEFAULT_PATH) -> bool:
	if not valid(data):
		return false
	var config = ConfigFile.new()
	config.set_value("checkpoint","state",data)
	var temp = path+".tmp"
	if config.save(temp)!=OK:
		return false
	var dest = ProjectSettings.globalize_path(path)
	var backup = ProjectSettings.globalize_path(path+".bak")
	if FileAccess.file_exists(path):
		if read_candidate(path).is_empty():
			# Never replace a usable backup with an invalid primary.
			if DirAccess.remove_absolute(dest)!=OK:
				return false
		else:
			if FileAccess.file_exists(path+".bak") and DirAccess.remove_absolute(backup)!=OK:
				return false
			if DirAccess.rename_absolute(dest,backup)!=OK:
				return false
	if DirAccess.rename_absolute(ProjectSettings.globalize_path(temp),dest)!=OK:
		if FileAccess.file_exists(path+".bak"):
			DirAccess.rename_absolute(backup,dest)
		return false
	return true

static func erase(path: String = DEFAULT_PATH) -> void:
	for candidate in [path,path+".bak",path+".tmp"]:
		if FileAccess.file_exists(candidate):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(candidate))
