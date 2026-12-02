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
	if not number(data.house_level,0,8) or not number(data.bat_level,0,8): return false
	if data.bosses>data.kills: return false
	if not number(data.hp,0.001,100) or not number(data.house_hp,0.001,150+45.0*data.house_level) or not number(data.stamina,0,100) or not number(data.remaining,0.0 if data.has("night") else 0.001,90) or not point(data.position):
		return false
	if not data.reputation is Array or data.reputation.size()!=3:
		return false
	for score in data.reputation:
		if not score is int or not number(score,-100,100):
			return false
	if not data.members is Array or data.members.size()>4 or not data.traps is Array or data.traps.size()>8 or not data.pickups is Array or data.pickups.size()>76:
		return false
	for m in data.members:
		if m is Dictionary and m.has("role") and (not m.role is int or not number(m.role,0,3)): return false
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
	if data.has("mode") and data.mode!="horde": return false
	if data.has("survival") and not Survival.valid_snapshot(data.survival): return false
	if data.has("defenses") and not Defenses.valid_snapshot(data.defenses): return false
	if data.has("district") and (not District.valid_snapshot(data.district) or data.district.day!=data.wave): return false
	for item in data.pickups:
		if item.has("supply") and item.supply!="" and not item.supply in Survival.ITEMS: return false
	if data.has("armory") and not Armory.valid_snapshot(data.armory):
		return false
	if data.has("campaign_goal") and (not data.campaign_goal is int or data.campaign_goal not in [0,10] or (data.campaign_goal>0 and data.wave>data.campaign_goal)): return false
	if data.has("tutorial_stage") and (not data.tutorial_stage is int or not number(data.tutorial_stage,0,4)): return false
	if data.has("initial_pickups") and (not data.initial_pickups is int or not number(data.initial_pickups,0,10000000)): return false
	if data.has("night"):
		if not valid_night(data.night,data.members.size()): return false
		if data.night.has("kills_at_dusk") and (not data.night.kills_at_dusk is int or not number(data.night.kills_at_dusk,0,data.kills)): return false
	return true

static func valid_night(n,roster: int) -> bool:
	if not n is Dictionary: return false
	for key in ["pending","spawn_slot","rng_state"]:
		if not n.get(key) is int: return false
	if n.pending<0 or n.pending>100 or n.spawn_slot<0 or n.spawn_slot>100: return false
	for key in ["spawn_clock","attack_clock","reload_clock","invulnerability"]:
		if not number(n.get(key),-5.0 if key=="spawn_clock" else 0.0,10.0): return false
	if n.has("melee_clock"):
		if not number(n.melee_clock,0.0,0.18) or not n.get("melee_weapon") is int or not number(n.melee_weapon,-1,1): return false
		if not n.get("melee_direction") is Vector3 or not n.melee_direction.is_finite() or absf(n.melee_direction.length()-1.0)>0.01 or absf(n.melee_direction.y)>0.01: return false
		if (n.melee_clock>0.0)!=(n.melee_weapon>=0): return false
	if not n.get("plan") is Dictionary: return false
	var plan = n.plan
	for key in ["kinds","sides","raiders"]:
		if not plan.get(key) is Array or plan[key].size()>100: return false
	if plan.kinds.size()!=plan.sides.size() or plan.kinds.size()!=plan.raiders.size() or plan.kinds.size()!=n.pending+n.spawn_slot: return false
	for i in range(plan.kinds.size()):
		if not plan.kinds[i] is int or not number(plan.kinds[i],0,6) or not plan.sides[i] is int or not number(plan.sides[i],0,3) or not plan.raiders[i] is int or not number(plan.raiders[i],-1,2): return false
	if not number(plan.get("interval"),0.1,10.0) or not plan.get("title") is String or not plan.get("event") is String: return false
	if plan.has("group_ends") or plan.has("group_intervals"):
		if not plan.get("group_ends") is Array or not plan.get("group_intervals") is Array: return false
		if plan.group_ends.size()<1 or plan.group_ends.size()>4 or plan.group_intervals.size()!=plan.group_ends.size(): return false
		var previous = 0
		for i in range(plan.group_ends.size()):
			var boundary = plan.group_ends[i]
			if not boundary is int or boundary<=previous or boundary>plan.kinds.size() or not number(plan.group_intervals[i],0.35,10.0): return false
			previous = boundary
		if previous!=plan.kinds.size() or not number(plan.get("breather"),1.0,10.0): return false
	for key in ["wood","metal"]:
		if not plan.get(key) is int or not number(plan[key],0,100): return false
	if not n.get("enemies") is Array or n.enemies.size()>32 or n.enemies.size()>n.spawn_slot: return false
	for e in n.enemies:
		if not e is Dictionary or not point(e.get("p")) or not point(e.get("last_seen")): return false
		if not e.get("kind") is int or not number(e.kind,0,6) or not e.get("kind_name") is String or e.kind_name.length()>128: return false
		if not number(e.get("hp"),0.001,2000) or not number(e.get("max_hp"),e.hp,2000): return false
		for key in ["cooldown","stagger","windup","memory_clock"]:
			if not number(e.get(key),0,10.0): return false
		if e.has("lane") and (not e.lane is int or not number(e.lane,0,3)): return false
		if e.has("remembered_actor") and (not e.remembered_actor is int or not number(e.remembered_actor,-2,roster-1)): return false
		if e.has("pattern"):
			for key in ["pattern","sequence","barrier_id"]:
				if not e.get(key) is int: return false
			if not number(e.pattern,0,5) or not number(e.sequence,0,1000000) or not number(e.barrier_id,-1,1000000): return false
		if not number(e.get("yaw"),-TAU,TAU) or not e.get("attack_player") is bool or not e.get("attack_ally") is int or not number(e.attack_ally,-1,roster-1): return false
	return true

static func capture_night(game) -> Dictionary:
	var active = []
	for e in game.enemies:
		active.append({"p":e.node.position,"yaw":e.node.rotation.y,"kind":e.kind,"kind_name":e.kind_name,"hp":e.hp,"max_hp":e.max_hp,"cooldown":e.cooldown,"stagger":e.stagger,"windup":e.windup,"attack_player":e.attack_player,"attack_ally":e.attack_ally,"memory_clock":e.memory_clock,"last_seen":e.last_seen,"pattern":e.pattern,"sequence":e.sequence,"barrier_id":e.barrier_id,"lane":e.lane,"remembered_actor":e.remembered_actor})
	return {"kills_at_dusk":game.kills_at_dusk,"pending":game.pending,"spawn_slot":game.spawn_slot,"spawn_clock":maxf(-5.0,game.spawn_clock),"attack_clock":game.attack_clock,"melee_clock":game.melee_clock,"melee_weapon":game.melee_weapon,"melee_direction":game.melee_direction,"reload_clock":game.armory.reload_clock,"invulnerability":game.player_invulnerability,"rng_state":game.rng.state,"plan":game.wave_plan.duplicate(true),"enemies":active}

static func capture(game) -> Dictionary:
	var members: Array = []
	for m in game.companions.members:
		members.append({"p":m["node"].position,"hp":m["hp"],"morale":m["morale"],"faction":-1,"role":m.role,"personality":{"loyalty":m["loyalty"],"experience":m["experience"],"fatigue":m["fatigue"]}})
	var traps: Array = []
	for trap in game.traps:
		traps.append({"p":trap["node"].position,"charges":trap["charges"]})
	var pickups: Array = []
	for item in game.pickups:
		pickups.append({"p":item["node"].position,"metal":item["metal"],"loot":item["loot"],"supply":item.get("supply","")})
	var result = {"version":VERSION,"mode":"horde","campaign_goal":game.campaign_goal,"tutorial_stage":game.tutorial_stage,"initial_pickups":game.initial_pickups,"wave":game.wave,"difficulty":game.difficulty,"wood":game.wood,"metal":game.metal,
		"kills":game.kills,"house_level":game.house_level,"bat_level":game.bat_level,"bosses":game.bosses_defeated,
		"hp":game.player_hp,"house_hp":game.house_hp,"remaining":maxf(0.0,game.remaining),"stamina":game.stamina,
		"position":game.player.position,"seed":game.wave_seed,"reputation":[0,0,0],
		"traded":0,"armory":game.armory.snapshot(),"survival":game.survival.snapshot(),"defenses":game.defenses.snapshot(),"district":game.district.snapshot(),"policy":game.companions.policy,"rally":game.companions.rally,"members":members,"traps":traps,"pickups":pickups}
	if game.phase==2: result["night"] = capture_night(game)
	return result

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
	if read_candidate(temp).is_empty():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(temp))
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
		# Keep the verified backup in place; read() already recovers it.
		return false
	return true

static func erase(path: String = DEFAULT_PATH) -> void:
	for candidate in [path,path+".bak",path+".tmp"]:
		if FileAccess.file_exists(candidate):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(candidate))
