extends Node3D
const Visual = preload("res://scripts/character_visual.gd")
const Arena = preload("res://scripts/arena.gd")
const Navigation = preload("res://scripts/navigation.gd")
const AINavigation = preload("res://scripts/ai_navigation.gd")
const Traits = preload("res://scripts/npc_traits.gd")
const Pattern = preload("res://scripts/attack_pattern.gd")
const NAMES = ["Mara", "Elías", "Noa", "Vera"]
const POLICIES = ["Autónomo", "Defender", "Recolectar", "Seguir", "Patrullar", "Retirarse"]
var rally: Vector3 = Vector3(0,0,2)
var formation_forward: Vector3 = Vector3.FORWARD
const ROLES = ["Vigilante","Constructor","Recolector","Médico"]
var members: Array[Dictionary] = []
var policy: int = 0
var think_clock: float = 0.0
const THINK_INTERVAL = 0.20
const FOLLOW_RANGE = 9.0
var game

func setup(controller) -> void:
	game = controller

func recruit(faction: int = -1,selected_role: int = -1) -> bool:
	if members.size() >= 4:
		return false
	var body = Node3D.new()
	add_child(body)
	body.position = Vector3(-2.0+members.size()*1.4,0,5.5)
	var visual = Visual.new()
	body.add_child(visual)
	if not visual.configure(false,members.size()%4):
		body.queue_free()
		return false
	var label = Label3D.new()
	label.position.y = 2.05
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 26
	label.pixel_size = 0.0048
	label.modulate = Color("#8ed5f2")
	body.add_child(label)
	var role = clampi(faction+1 if selected_role<0 else selected_role,0,3)
	visual.set_variant(role)
	var traits = Traits.profile(role)
	var member = {"traits":traits,"loyalty":traits.loyalty,"experience":0.0,"fatigue":0.0,"route_clock":0.0,"role":role,"node":body,"visual":visual,"label":label,"name":NAMES[members.size()],"hp":100.0,
		"morale":75.0,"action":"Seguir","target":body.position,"waypoint":body.position,"cooldown":0.0,"treatment":-2,"enemy_id":0,"pickup_id":0,"recovering":false,"stuck":0.0,"faction":faction}
	members.append(member)
	refresh_label(member)
	return true

func refresh_label(m: Dictionary) -> void:
	m.node.visible = m.hp>0.0
	m["label"].text = "%s · %d%%" % [m["name"],ceili(m["hp"])]
	m["label"].modulate = Color("#ef9e80") if m["hp"]<30 else Color("#a3d4e2")

func cycle_policy() -> void:
	policy = (policy+1)%POLICIES.size()
	game.notify("Compañeros: "+POLICIES[policy])
	think_clock = 0.0

func role_count(role: int) -> int:
	var count = 0
	for member in members:
		if member["role"]==role and member["hp"]>0.0:
			count += 1
	return count

func set_rally(position: Vector3) -> void:
	rally = Navigation.free_point(position,game.ai_navigation.all_rects())
	policy = 1
	think_clock = 0.0
	game.notify("Aliados: defender punto marcado.")

func patrol_position(index: int) -> Vector3:
	var points = [Vector3(-4,0,2),Vector3(4,0,2),Vector3(4,0,-7),Vector3(-4,0,-7)]
	return points[index%4]

func nearest_enemy(p: Vector3, radius: float, require_los: bool = true) -> int:
	var index = -1
	var distance = radius
	for i in range(game.enemies.size()):
		var enemy = game.enemies[i]["node"] as Node3D
		var d = p.distance_to(enemy.position)
		if d < distance and (not require_los or not Navigation.blocked(p,enemy.position,game.ai_navigation.all_rects())):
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
				if j!=member_index and members[j].hp>0.0 and members[j]["action"]=="Recolectar" and item.position.distance_to(members[j]["target"])<0.3:
					d += 8.0
		if d < distance and (not require_los or not Navigation.blocked(p,item.position,game.ai_navigation.all_rects())):
			distance = d
			index = i
	return index

func enemy_by_id(id: int) -> int:
	if id==0:
		return -1
	for i in range(game.enemies.size()):
		if game.enemies[i]["node"].get_instance_id()==id:
			return i
	return -1

func pickup_by_id(id: int) -> int:
	if id==0:
		return -1
	for i in range(game.pickups.size()):
		if game.pickups[i]["node"].get_instance_id()==id:
			return i
	return -1

func follow_position(index: int) -> Vector3:
	var velocity: Vector3 = game.motion.velocity
	velocity.y = 0.0
	if velocity.length_squared()>0.1:
		formation_forward = velocity.normalized()
	var forward = formation_forward
	var side = Vector3(-forward.z,0,forward.x)
	var lateral = -1.5 if index%2==0 else 1.5
	return Navigation.free_point(game.player.position-forward*(2.0+float(floori(index/2.0))*1.1)+side*lateral,game.ai_navigation.all_rects())

func select_enemy(m: Dictionary,p: Vector3) -> int:
	var selected = -1
	var best_score = INF
	for i in range(game.enemies.size()):
		var enemy = game.enemies[i]
		var pos: Vector3 = enemy.node.position
		var distance = pos.distance_to(p)
		if distance>18.0 or (policy==1 and pos.distance_to(rally)>11.0): continue
		var score = distance+minf(pos.distance_to(game.player.position),pos.distance_to(Arena.HOUSE))*0.40
		if enemy.windup>0.0 and enemy.attack_player: score -= 5.5
		if enemy.windup>0.0 and enemy.attack_ally>=0: score -= 2.0
		if enemy.kind==5: score -= 2.3
		if enemy.kind==3 and m.role==0: score -= 1.8
		if enemy.hp<30.0: score -= 1.4
		if enemy.node.get_instance_id()==m.enemy_id: score -= 1.2
		if Navigation.blocked(p,pos,game.ai_navigation.all_rects()): score += 2.0
		for other in members:
			if other.hp>0.0 and other.node!=m.node and other.enemy_id==enemy.node.get_instance_id(): score += 2.5
		if score<best_score:
			best_score = score
			selected = i
	return selected

func hazard_score(p: Vector3) -> float:
	var risk = 0.0
	for e in game.enemies:
		if e.windup<=0.0 or e.windup>1.3: continue
		if Pattern.contains(e.node.position,-e.node.global_basis.z,p,e.pattern) and not Navigation.blocked(e.node.position,p,game.ai_navigation.all_rects()):
			risk += 4.0 if e.kind==3 else 2.0
	return risk

func evasive_position(p: Vector3) -> Vector3:
	var danger = hazard_score(p)
	if danger<=0.0: return p
	var best = p
	var score = danger*12.0
	var rects: Array = game.ai_navigation.all_rects()
	for i in range(12):
		var angle = TAU*float(i)/12.0
		var q = Navigation.free_point(p+Vector3(cos(angle),0,sin(angle))*2.8,rects)
		if Navigation.blocked(p,q,rects): continue
		var cost = hazard_score(q)*12.0+Traits.danger_score(q,game.enemies)*2.0+p.distance_to(q)*0.2
		if cost<score:
			score = cost
			best = q
	return best

func decide(m: Dictionary, index: int) -> void:
	var p: Vector3 = m["node"].position
	var role = int(m["role"])
	var previous_action = String(m["action"])
	var hp = float(m["hp"])
	var enemy = select_enemy(m,p) if game.phase==2 else -1
	var chosen = "Seguir"
	var target = follow_position(index)
	var threshold = Traits.retreat_threshold(m["traits"],float(m["morale"]))
	var danger = Traits.danger_score(p,game.enemies) if game.phase==2 else 0.0
	threshold = minf(65.0,threshold+maxf(0.0,danger-1.0)*3.0+maxf(0.0,45.0-float(m["loyalty"]))*0.20)
	if hp<maxf(30.0,threshold) or (m["recovering"] and hp<65.0) or policy==5 or (game.phase==2 and m["morale"]<18.0):
		m["recovering"] = true
		chosen = "Retirarse"
		target = Arena.BENCH+Vector3(-1.8-float(index%2)*0.6,0,0.9+float(index/2)*0.9)
		if game.phase==2:
			target = escape_target(p,target,index)
	elif game.phase==2:
		m["recovering"] = false
		if policy==3 and p.distance_to(game.player.position)>3.2 and nearest_enemy(p,2.5)<0:
			chosen = "Seguir"
		elif role==3 and policy==0 and m.cooldown<=0.0 and treatment_target(index)!=-2 and nearest_enemy(p,3.8)<0:
			var patient = treatment_target(index)
			var patient_pos = treatment_position(patient)
			if Traits.danger_score(patient_pos,game.enemies)<0.9:
				chosen = "Curar"
				m.treatment = patient
				target = patient_pos
			elif enemy>=0:
				chosen = "Defender"
				m.enemy_id = game.enemies[enemy].node.get_instance_id()
				target = game.enemies[enemy].node.position
		elif enemy>=0:
			chosen = "Defender"
			m["enemy_id"] = game.enemies[enemy]["node"].get_instance_id()
			target = game.enemies[enemy]["node"].position
		else:
			chosen = "Defender"
			if policy==1:
				target = rally+Vector3(-1.5+index,0,1.0)
			elif policy==4:
				chosen = "Patrullar"
				target = patrol_position(int(m.get("patrol",index)))
			else:
				target = patrol_position(index)
	else:
		m["recovering"] = false
		m["enemy_id"] = 0
		var job = int(game.survival.jobs[index]) if policy==0 else 0
		if job==4:
			chosen = "Retirarse"
			target = Arena.BENCH+Vector3(-1.8,0,0.9)
		elif job==3:
			chosen = "Defender"
			target = patrol_position(index)
		elif job==2 and game.wood>=2 and game.house_hp<game.house_max-25:
			chosen = "Reparar"
			target = Arena.BENCH+Vector3(-1.8,0,0.9)
		elif policy==3 or (policy==0 and job==0 and p.distance_to(game.player.position)>FOLLOW_RANGE and role==0):
			chosen = "Seguir"
		elif policy==1:
			chosen = "Defender"
			target = rally+Vector3(-1.5+index,0,1.0)
		elif policy==4:
			chosen = "Patrullar"
			target = patrol_position(int(m.get("patrol",index)))
		elif job!=1 and role==3 and m["cooldown"]<=0.0 and treatment_target(index)!=-2:
			chosen = "Curar"
			m["treatment"] = treatment_target(index)
			target = treatment_position(m["treatment"])
		elif job!=1 and game.wood>=2 and game.house_hp<game.house_max-25 and m["cooldown"]<=0.0 and (policy!=2 or role==1):
			chosen = "Reparar"
			target = Arena.BENCH+Vector3(-1.8,0,0.9)
		else:
			var pickup = pickup_by_id(m["pickup_id"])
			if pickup<0:
				pickup = nearest_pickup(p,false,index)
			if pickup>=0:
				chosen = "Recolectar"
				m["pickup_id"] = game.pickups[pickup]["node"].get_instance_id()
				target = game.pickups[pickup]["node"].position
			elif policy==0 and job==0:
				# With no work pending, survivors keep watch rather than stand
				# indefinitely beside the player. Existing orders take priority.
				chosen = "Patrullar"
				target = patrol_position(int(m.get("patrol",index)))
	if chosen=="Patrullar" and p.distance_to(target)<1.0:
		m["patrol"] = (int(m.get("patrol",index))+1)%4
		target = patrol_position(m["patrol"])
	if chosen!="Defender":
		m["enemy_id"] = 0
	if chosen!="Recolectar":
		m["pickup_id"] = 0
	m["action"] = chosen
	target = Navigation.free_point(target,game.ai_navigation.all_rects())
	if previous_action!=chosen or target.distance_to(m["target"])>0.8 or p.distance_to(m["waypoint"])<0.22:
		m["waypoint"] = game.ai_navigation.next_waypoint(p,target)
	m["target"] = target
	refresh_label(m)

func escape_target(p: Vector3,preferred: Vector3,index: int) -> Vector3:
	var options: Array[Vector3] = [preferred,Vector3(-8,0,8),Vector3(8,0,8),Vector3(-8,0,-10),Vector3(8,0,-10)]
	for i in range(8):
		var angle = TAU*float(i)/8.0
		options.append(p+Vector3(cos(angle),0,sin(angle))*6.0)
	var selected = Navigation.free_point(preferred,game.ai_navigation.all_rects())
	var score = INF
	for raw in options:
		var point = Navigation.free_point(raw,game.ai_navigation.all_rects())
		var risk = Traits.danger_score(point,game.enemies)*12.0
		var cost = p.distance_to(point)*0.28+point.distance_to(preferred)*0.16+risk
		if Navigation.blocked(p,point,game.ai_navigation.all_rects()):
			cost += 2.0
		for i in range(members.size()):
			if i!=index and members[i]["hp"]>0.0 and point.distance_to(members[i]["node"].position)<1.0:
				cost += 2.0
		if cost<score:
			score = cost
			selected = point
	return selected

func treatment_target(self_index: int) -> int:
	var target = -1 if patient_needs_treatment(-1) else -2
	var lowest = game.player_hp if target==-1 else 75.0
	for i in range(members.size()):
		if i==self_index:
			continue
		var hp = float(members[i]["hp"])
		if hp>0.0 and hp<lowest:
			target = i
			lowest = hp
	return target

func patient_needs_treatment(index: int) -> bool:
	if index==-1: return game.player_hp>0.0 and game.player_hp<75.0
	return index>=0 and index<members.size() and float(members[index].hp)>0.0 and float(members[index].hp)<75.0

func treatment_position(index: int) -> Vector3:
	if index>=0 and index<members.size():
		return members[index]["node"].position
	return game.player.position

func step(delta: float) -> void:
	think_clock -= delta
	var rethink = think_clock<=0.0
	if rethink:
		think_clock = THINK_INTERVAL
	for i in range(members.size()-1,-1,-1):
		var m = members[i]
		var body = m["node"] as Node3D
		var visual = m["visual"]
		m["cooldown"] = maxf(0.0,float(m["cooldown"])-delta)
		m["fatigue"] = clampf(float(m["fatigue"])+(0.5 if game.phase==2 else -0.8)*delta,0.0,100.0)
		if float(m["hp"])<=0:
			m["action"] = "Caído"
			visual.set_frozen(true)
			refresh_label(m)
			continue
		if rethink or (m["action"]=="Curar" and not patient_needs_treatment(int(m.treatment))) or (m["action"]=="Defender" and game.phase==2 and m["enemy_id"]!=0 and enemy_by_id(m["enemy_id"])<0) or (m["action"]=="Recolectar" and pickup_by_id(m["pickup_id"])<0):
			decide(m,i)
		var p = body.position
		var target: Vector3 = m["target"]
		# Follow the live patient or enemy between decision ticks. Keep the
		# existing collision-safe steering and do not redirect committed hits.
		if m.action=="Curar" and patient_needs_treatment(int(m.treatment)):
			target = treatment_position(int(m.treatment))
		elif m.action=="Defender" and game.phase==2:
			var pursuit: int = enemy_by_id(int(m.enemy_id))
			if pursuit>=0: target = game.enemies[pursuit].node.position
		target = Navigation.free_point(target,game.ai_navigation.all_rects()) if m.action=="Curar" or (m.action=="Defender" and game.phase==2 and int(m.enemy_id)!=0) else target
		m.target = target
		var role = int(m["role"])
		var enemy_index = nearest_enemy(p,2.0)
		var holding_melee = m["action"] not in ["Retirarse","Curar"] and game.phase==2 and enemy_index>=0
		if game.phase==2 and hazard_score(p)>0.0:
			var evade = evasive_position(p)
			if evade.distance_to(p)>0.1:
				body.position = AINavigation.move_safe(p,(evade-p).limit_length(6.0*delta),game.ai_navigation.all_rects())
				m.route_clock = 0.0
				visual.animate(body.position.distance_to(p)>0.001,delta)
				continue
		if holding_melee and m["cooldown"]<=0.0:
			var preferred = enemy_by_id(m.enemy_id)
			if preferred>=0 and game.enemies[preferred].node.position.distance_to(p)<2.0 and not Navigation.blocked(p,game.enemies[preferred].node.position,game.ai_navigation.all_rects()): enemy_index = preferred
			var enemy = game.enemies[enemy_index]["node"] as Node3D
			var aim = enemy.position-p
			aim.y = 0
			if aim.length_squared()>0.001:
				body.look_at(p+aim)
			visual.strike()
			game.damage_enemy(enemy_index,(32.0 if role==0 else 25.0)*float(m["traits"].skill)*(1.0+float(m["experience"])*0.003),aim.normalized()*0.55)
			m["experience"] = minf(100.0,float(m["experience"])+1.0)
			m["cooldown"] = 0.85 if role==0 else 1.0
		if m["action"] == "Recolectar":
			var pickup = pickup_by_id(m["pickup_id"])
			if pickup>=0 and p.distance_to(game.pickups[pickup]["node"].position)<1.15 and not Navigation.blocked(p,game.pickups[pickup]["node"].position,game.ai_navigation.all_rects()):
				if game.collect_pickup(pickup,true):
					m["experience"] = minf(100.0,float(m["experience"])+0.5)
				m["pickup_id"] = 0
		if m["action"] == "Reparar" and game.phase==1 and p.distance_to(Arena.BENCH)<2.8 and game.wood>=2 and game.house_hp<game.house_max-25 and m["cooldown"]<=0:
			game.wood -= 2
			game.house_hp = minf(game.house_max,game.house_hp+(35 if role==1 else 25))
			m["cooldown"] = 5.0
			m["experience"] = minf(100.0,float(m["experience"])+1.0)
		if m["action"] == "Retirarse" and game.phase==1 and p.distance_to(Arena.BENCH)<3.0:
			m["hp"] = minf(100.0,float(m["hp"])+delta*6.0)
			m["morale"] = minf(100.0,float(m["morale"])+delta*10.0)
		if m["action"]=="Curar" and patient_needs_treatment(int(m.treatment)) and m["cooldown"]<=0.0 and p.distance_to(treatment_position(m["treatment"]))<1.6 and not Navigation.blocked(p,treatment_position(m["treatment"]),game.ai_navigation.all_rects()):
			var patient = int(m["treatment"])
			if patient==-1:
				game.player_hp = minf(100.0,game.player_hp+15.0)
			elif patient>=0 and members[patient]["hp"]>0.0:
				members[patient]["hp"] = minf(100.0,float(members[patient]["hp"])+15.0)
				members[patient]["morale"] = minf(100.0,float(members[patient]["morale"])+5.0)
				members[patient]["loyalty"] = minf(100.0,float(members[patient]["loyalty"])+2.0)
			m["cooldown"] = 20.0
			m["experience"] = minf(100.0,float(m["experience"])+1.0)
			game.notify("El médico atendió a un superviviente.")
		var waypoint: Vector3 = m["waypoint"]
		if not holding_melee and p.distance_to(target)>0.85:
			waypoint = game.ai_navigation.steer(p,target,m,delta)
			m["waypoint"] = waypoint
		var direction = waypoint-p
		direction.y = 0.0
		var moving = not holding_melee and p.distance_to(target)>0.85 and direction.length()>0.05
		if moving:
			var speed = 4.5 if role==2 else 4.0
			if m["action"]=="Seguir" and p.distance_to(game.player.position)>4.0:
				speed = 7.1
			if m["action"]=="Retirarse":
				speed = 5.8
			var steering = direction.normalized()
			for other in members:
				if other["node"]==body or other["hp"]<=0:
					continue
				var diff: Vector3 = p-other["node"].position
				var dist = diff.length()
				if dist>0.01 and dist<0.9:
					steering += diff.normalized()*(0.9-dist)*1.4
				elif dist<=0.01:
					steering += Vector3(0.5 if body.get_instance_id()<other["node"].get_instance_id() else -0.5,0,0)
			speed *= 1.0-float(m["fatigue"])*0.0015
			body.position = AINavigation.move_safe(p,steering.limit_length(1.0)*minf(speed*delta,direction.length()),game.ai_navigation.all_rects())
			body.position.x = clampf(body.position.x,-Arena.LIMIT,Arena.LIMIT)
			body.position.z = clampf(body.position.z,-Arena.LIMIT,Arena.LIMIT)
			var actual = body.position-p
			if actual.length_squared()>0.000001:
				body.look_at(body.position+actual)
				m["stuck"] = 0.0
			else:
				m["stuck"] += delta
				if m["stuck"]>0.3:
					m["waypoint"] = game.ai_navigation.next_waypoint(body.position,target)
					m["stuck"] = 0.0
			moving = actual.length_squared()>0.000001
		visual.animate(moving,delta)

func hurt(index: int, amount: float) -> void:
	if index<0 or index>=members.size():
		return
	var m = members[index]
	var was_alive = float(m["hp"])>0.0
	m.visual.react_hit()
	m["hp"] = maxf(0.0,float(m["hp"])-amount)
	if was_alive and float(m["hp"])<=0.0:
		for other in members:
			if other["hp"]>0.0:
				other["morale"] = maxf(0.0,float(other["morale"])-18.0)
				other["loyalty"] = maxf(0.0,float(other["loyalty"])-4.0)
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
		if d<distance and not Navigation.blocked(p,pos,game.ai_navigation.all_rects()):
			selected = i
			distance = d
	return selected

func dawn() -> void:
	for m in members:
		if m["hp"]>0:
			m["enemy_id"] = 0
			m["pickup_id"] = 0
			m["hp"] = minf(100.0,float(m["hp"])+15.0)
			m["morale"] = minf(100.0,float(m["morale"])+12.0)
			m["loyalty"] = minf(100.0,float(m["loyalty"])+2.0)
			m["fatigue"] = maxf(0.0,float(m["fatigue"])-25.0)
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
