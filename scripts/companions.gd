extends Node3D
const Visual = preload("res://scripts/character_visual.gd")
const Arena = preload("res://scripts/arena.gd")
const Navigation = preload("res://scripts/navigation.gd")
const NAMES = ["Mara", "Elías", "Noa", "Vera"]
const POLICIES = ["Autónomo", "Defender", "Recolectar"]
const ROLES = ["Vigilante","Constructor","Recolector","Médico"]
var members: Array[Dictionary] = []
var policy: int = 0
var think_clock: float = 0.0
var game

func setup(controller) -> void:
	game = controller

func recruit(faction: int = -1) -> bool:
	if members.size() >= 4:
		return false
	var body = Node3D.new()
	add_child(body)
	body.position = Vector3(-2.0+members.size()*1.4,0,5.5)
	var visual = Visual.new()
	body.add_child(visual)
	if not visual.configure(false):
		body.queue_free()
		return false
	var label = Label3D.new()
	label.position.y = 2.05
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 34
	label.pixel_size = 0.0055
	label.modulate = Color("#8ed5f2")
	body.add_child(label)
	var role = clampi(faction+1,0,3)
	var member = {"role":role,"node":body,"visual":visual,"label":label,"name":NAMES[members.size()],"hp":100.0,
		"morale":75.0,"action":"Seguir","target":body.position,"waypoint":body.position,"cooldown":0.0,"treatment":-2,"faction":faction}
	members.append(member)
	refresh_label(member)
	return true

func refresh_label(m: Dictionary) -> void:
	m["label"].text = "%s · %s · %d%%\n%s" % [m["name"],ROLES[m["role"]],ceili(m["hp"]),m["action"]]

func cycle_policy() -> void:
	policy = (policy+1)%POLICIES.size()
	game.notify("Compañeros: "+POLICIES[policy])
	think_clock = 0.0

func nearest_enemy(p: Vector3, radius: float, require_los: bool = true) -> int:
	var index = -1
	var distance = radius
	for i in range(game.enemies.size()):
		var enemy = game.enemies[i]["node"] as Node3D
		var d = p.distance_to(enemy.position)
		if d < distance and (not require_los or not Navigation.blocked(p,enemy.position)):
			distance = d
			index = i
	return index

func nearest_pickup(p: Vector3, require_los: bool = false, member_index: int = -1) -> int:
	var index = -1
	var distance = INF
	for i in range(game.pickups.size()):
		var item = game.pickups[i]["node"] as Node3D
		var d = p.distance_to(item.position)
		if member_index>=0:
			for j in range(members.size()):
				if j!=member_index and members[j]["action"]=="Recolectar" and item.position.distance_to(members[j]["target"])<0.3:
					d += 8.0
		if d < distance and (not require_los or not Navigation.blocked(p,item.position)):
			distance = d
			index = i
	return index

func decide(m: Dictionary, index: int) -> void:
	var p: Vector3 = m["node"].position
	var scores = {"Seguir":10.0,"Defender":0.0,"Recolectar":0.0,"Reparar":0.0,"Retirarse":0.0,"Curar":0.0}
	var role = int(m["role"])
	if float(m["hp"])<30:
		scores["Retirarse"] = 100.0
	if game.phase == 2:
		scores["Defender"] = 75.0 if nearest_enemy(p,12.0,false)>=0 else 25.0
		if float(m["morale"])<20:
			scores["Retirarse"] = 85.0
	else:
		scores["Recolectar"] = 55.0 if nearest_pickup(p,false,index)>=0 else 0.0
		if role==2 and scores["Recolectar"]>0.0:
			scores["Recolectar"] += 16.0
		if game.wood>=4 and game.house_hp<game.house_max-25:
			scores["Reparar"] = 84.0 if role==1 else 72.0
		if role==3 and m["cooldown"]<=0.0:
			var treatment = treatment_target(index)
			if treatment != -2:
				m["treatment"] = treatment
				scores["Curar"] = 92.0
	if policy == 1 and game.phase==2:
		scores["Defender"] += 12.0
	elif policy == 2 and game.phase == 1:
		scores["Recolectar"] += 30.0
	var chosen = "Seguir"
	for key in scores:
		if scores[key]>scores[chosen]:
			chosen = key
	m["action"] = chosen
	match chosen:
		"Retirarse", "Reparar":
			m["target"] = Arena.BENCH+Vector3(-1.8,0,0.9)
		"Recolectar":
			var pickup = nearest_pickup(p,false,index)
			if pickup>=0:
				m["target"] = game.pickups[pickup]["node"].position
		"Curar":
			m["target"] = treatment_position(m["treatment"])
		"Defender":
			var enemy = nearest_enemy(p,12.0,false)
			if enemy>=0:
				m["target"] = game.enemies[enemy]["node"].position
			else:
				m["target"] = Arena.HOUSE+Vector3(-4.0+index*2.0,0,4.0)
		_:
			m["target"] = game.player.position+Vector3(-1.5+index*1.5,0,1.8)
	m["target"] = Navigation.free_point(m["target"])
	m["waypoint"] = Navigation.waypoint(p,m["target"])
	refresh_label(m)

func treatment_target(self_index: int) -> int:
	var target = -1 if game.player_hp<75 else -2
	var lowest = game.player_hp if target==-1 else 75.0
	for i in range(members.size()):
		if i==self_index:
			continue
		var hp = float(members[i]["hp"])
		if hp>0.0 and hp<lowest:
			target = i
			lowest = hp
	return target

func treatment_position(index: int) -> Vector3:
	if index>=0 and index<members.size():
		return members[index]["node"].position
	return game.player.position

func step(delta: float) -> void:
	think_clock -= delta
	var rethink = think_clock<=0.0
	if rethink:
		think_clock = 0.35
	for i in range(members.size()-1,-1,-1):
		var m = members[i]
		var body = m["node"] as Node3D
		var visual = m["visual"]
		m["cooldown"] = maxf(0.0,float(m["cooldown"])-delta)
		if float(m["hp"])<=0:
			m["action"] = "Caído"
			visual.set_frozen(true)
			refresh_label(m)
			continue
		if rethink:
			decide(m,i)
		var p = body.position
		var target: Vector3 = m["target"]
		var role = int(m["role"])
		var enemy_index = nearest_enemy(p,2.1)
		if m["action"] == "Defender" and enemy_index>=0 and m["cooldown"]<=0.0:
			var enemy = game.enemies[enemy_index]["node"] as Node3D
			var aim = enemy.position-p
			aim.y = 0
			if aim.length_squared()>0.001:
				body.look_at(p+aim)
			visual.strike()
			game.damage_enemy(enemy_index,30.0 if role==0 else 22.0,aim.normalized()*0.45)
			m["cooldown"] = 1.1
		if m["action"] == "Recolectar":
			var pickup = nearest_pickup(p,true)
			if pickup>=0 and p.distance_to(game.pickups[pickup]["node"].position)<1.15:
				game.collect_pickup(pickup)
		if m["action"] == "Reparar" and p.distance_to(Arena.BENCH)<2.8 and game.wood>=4 and game.house_hp<game.house_max-25 and m["cooldown"]<=0:
			game.wood -= 2
			game.house_hp = minf(game.house_max,game.house_hp+(35 if role==1 else 25))
			m["cooldown"] = 5.0
		if m["action"] == "Retirarse" and game.phase==1 and p.distance_to(Arena.BENCH)<3.0:
			m["hp"] = minf(100.0,float(m["hp"])+delta*6.0)
			m["morale"] = minf(100.0,float(m["morale"])+delta*10.0)
		if m["action"]=="Curar" and m["cooldown"]<=0.0 and p.distance_to(treatment_position(m["treatment"]))<1.6:
			var patient = int(m["treatment"])
			if patient==-1:
				game.player_hp = minf(100.0,game.player_hp+15.0)
			elif patient>=0 and members[patient]["hp"]>0.0:
				members[patient]["hp"] = minf(100.0,float(members[patient]["hp"])+15.0)
			m["cooldown"] = 20.0
			game.notify("El médico atendió a un superviviente.")
		var waypoint: Vector3 = m["waypoint"]
		if p.distance_to(waypoint)<0.22 and p.distance_to(target)>0.85:
			waypoint = Navigation.waypoint(p,target)
			m["waypoint"] = waypoint
		var direction = waypoint-p
		direction.y = 0.0
		var moving = p.distance_to(target)>0.85 and direction.length()>0.05
		if moving:
			var next = p+direction.normalized()*minf((4.3 if role==2 else 3.7)*delta,direction.length())
			if not game.blocks_zombie(next):
				body.position = next
			elif not game.blocks_zombie(Vector3(next.x,0,p.z)):
				body.position.x = next.x
			elif not game.blocks_zombie(Vector3(p.x,0,next.z)):
				body.position.z = next.z
			body.position.x = clampf(body.position.x,-Arena.LIMIT,Arena.LIMIT)
			body.position.z = clampf(body.position.z,-Arena.LIMIT,Arena.LIMIT)
			body.look_at(p+direction)
		visual.animate(moving,delta)

func hurt(index: int, amount: float) -> void:
	if index<0 or index>=members.size():
		return
	var m = members[index]
	var was_alive = float(m["hp"])>0.0
	m["hp"] = maxf(0.0,float(m["hp"])-amount)
	if was_alive and float(m["hp"])<=0.0:
		for other in members:
			if other["hp"]>0.0:
				other["morale"] = maxf(0.0,float(other["morale"])-18.0)
		game.notify("%s ha caído." % m["name"])
	m["morale"] = maxf(0.0,float(m["morale"])-amount*0.5)
	refresh_label(m)

func nearest_living(p: Vector3, radius: float) -> int:
	var selected = -1
	var distance = radius
	for i in range(members.size()):
		var m = members[i]
		if m["hp"]<=0:
			continue
		var pos: Vector3 = m["node"].position
		var d = p.distance_to(pos)
		if d<distance and not Navigation.blocked(p,pos):
			selected = i
			distance = d
	return selected

func dawn() -> void:
	for m in members:
		if m["hp"]>0:
			m["hp"] = minf(100.0,float(m["hp"])+15.0)
			m["morale"] = minf(100.0,float(m["morale"])+12.0)
		refresh_label(m)

func freeze(value: bool) -> void:
	for m in members:
		m["visual"].set_frozen(value or m["hp"]<=0)

func summary() -> String:
	var living = 0
	for m in members:
		if m["hp"]>0:
			living += 1
	return "%d/%d · %s" % [living,members.size(),POLICIES[policy]]
