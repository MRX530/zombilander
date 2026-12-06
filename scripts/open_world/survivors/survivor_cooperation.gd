extends RefCounted
## Direct reports only; no propagation of second-hand information.
const TTL: float = 2.0
const RADIUS: float = 8.0
var clock: float = 0.0
var reports: Dictionary = {}
var claims: Dictionary = {}
var received: int = 0
var treatments: int = 0

func begin(active: Dictionary,dt: float) -> void:
	clock += dt
	for id in reports.keys():
		if not active.has(id) or float(reports[id].expires)<=clock: reports.erase(id)
	for id in claims.keys():
		if not active.has(id) or not active.has(claims[id].medic) or float(claims[id].expires)<=clock: claims.erase(id)

static func allied(a: Dictionary,b: Dictionary,diplomacy) -> bool:
	return a.group==b.group or diplomacy.allied(a.get("faction",""),b.get("faction",""))

func publish(actor: Dictionary,threat: Dictionary) -> void:
	if threat.is_empty() or bool(threat.get("remembered",false)): return
	reports[actor.id] = {"position":threat.position,"expires":clock+TTL}

func receive(actor: Dictionary,active: Dictionary,index,diplomacy,line: Callable) -> Dictionary:
	var p: Vector2 = actor.position
	var best: Dictionary = {}
	var distance: float = 81.0
	for id in index.query(p,RADIUS):
		if id==actor.id or not reports.has(id) or not active.has(id): continue
		var reporter: Dictionary = active[id]
		if not allied(actor,reporter,diplomacy): continue
		if line.is_valid() and not bool(line.call(p,reporter.position)): continue
		var report: Dictionary = reports[id]
		if float(report.expires)<=clock: continue
		var d: float = p.distance_squared_to(report.position)
		if d<distance:
			distance = d
			best = {"position":report.position,"remembered":true,"shared":true}
	if not best.is_empty(): received += 1
	return best

func patient(actor: Dictionary,active: Dictionary,index,_diplomacy) -> Dictionary:
	if actor.hp<40.0 or actor.fatigue>=85.0: return {}
	var p: Vector2 = actor.position
	var best: Dictionary = {}
	var score: float = -INF
	for id in index.query(p,12.0):
		if id==actor.id or not active.has(id): continue
		var other: Dictionary = active[id]
		# Existing medical action permits same group or same faction only.
		if other.group!=actor.group and (actor.get("faction","")=="" or actor.get("faction","")!=other.get("faction","")): continue
		if other.hp>=75.0 or other.hp<=0.0: continue
		if claims.has(id) and claims[id].medic!=actor.id: continue
		var priority: float = 100.0-float(other.hp)-p.distance_to(other.position)*2.0
		if priority>score:
			score = priority
			best = {"task":"assist","goal":other.position,"patient":id}
	return best

func claim(patient_id: String,medic_id: String) -> void:
	for id in claims.keys():
		if id!=patient_id and claims[id].medic==medic_id: claims.erase(id)
	claims[patient_id] = {"medic":medic_id,"expires":clock+TTL}

func release(medic_id: String) -> void:
	for id in claims.keys():
		if claims[id].medic==medic_id: claims.erase(id)

func stats() -> Dictionary:
	return {"reports":reports.size(),"received":received,"claims":claims.size(),"treatments":treatments}
