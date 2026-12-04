extends RefCounted
## Visual identity follows the existing interior classification. No new sites,
## collision volumes or interaction slots are introduced by these reliefs.
const Sites = preload("res://scripts/open_world/generation/exploration_sites.gd")
const COLORS := {"grocer":"ochre","pharmacy":"sage","workshop":"rust","distribution":"slate","first_aid":"sage","church":"stone","school":"ochre"}
static func identity(data: Dictionary) -> String:
	if data.kind in ["church","school"]: return data.kind
	return Sites.key(data)

static func decorate(kit, data: Dictionary, profile: Dictionary) -> void:
	var id: String = identity(data)
	var w: float = profile.width
	var d: float = profile.depth
	var h: float = profile.wall_height
	var z: float = d*0.5+0.10
	var door: Vector2 = profile.door
	var accent: String = COLORS.get(id,"slate")
	if id=="church":
		church(kit,profile)
	elif id=="school":
		for s in [-1.0,1.0]:
			kit.piece("ochre",Vector3(s*w*0.36,h*0.58,z),Vector3(w*0.24,0.24,0.12))
			for i in range(3): kit.piece("dark",Vector3(s*w*0.36+(i-1)*w*0.07,h*0.42,z),Vector3(w*0.055,1.0,0.07))
	else:
		# Continuous branded fascia and sunshade above the existing doorway.
		var board_y: float = maxf(door.y+0.45,h-0.43)
		var board_h: float = minf(0.58,maxf(0.28,h-door.y-0.45))
		var span: float = w*0.88
		kit.piece(accent,Vector3(0,board_y,z+0.12),Vector3(span,board_h,0.15))
		kit.piece("trim",Vector3(0,board_y+board_h*0.5,z+0.16),Vector3(span+0.08,0.065,0.19))
		kit.piece("trim",Vector3(0,board_y-board_h*0.5,z+0.16),Vector3(span+0.08,0.065,0.19))
		var shade_y: float = door.y+0.22
		var projection: float = 0.82 if id in ["grocer","pharmacy"] else 0.60
		var strips: int = 12 if id in ["grocer","pharmacy"] else 8
		for i in range(strips):
			var x: float = (float(i)+0.5)*span/strips-span*0.5
			var finish: String = "trim" if id=="grocer" and i%2==1 else accent
			kit.piece(finish,Vector3(x,shade_y,z+projection*0.5),Vector3(span/strips+0.006,0.075,projection),0.0,0.12)
		kit.piece(accent,Vector3(0,shade_y-0.08,z+projection),Vector3(span,0.17,0.065))
		# Storefront shutters and stockroom vents are beside, never across, the entrance.
		var flank: float = (w-door.x)*0.5
		var panel_w: float = minf(flank*0.64,2.15)
		for s in [-1.0,1.0]:
			var x: float = s*(door.x*0.5+flank*0.50)
			kit.piece("dark",Vector3(x,1.45,z+0.035),Vector3(panel_w,1.22,0.08))
			if id in ["workshop","distribution"]:
				for j in range(8): kit.piece("metal",Vector3(x,0.94+j*0.145,z+0.095),Vector3(panel_w-0.08,0.116,0.065))
			else:
				kit.piece("glass",Vector3(x,1.45,z+0.09),Vector3(panel_w-0.13,1.08,0.055))
				for j in range(1,4): kit.piece("metal",Vector3(x-panel_w*0.5+panel_w*j/4.0,1.45,z+0.13),Vector3(0.032,1.10,0.045))
				kit.piece("trim",Vector3(x,0.80,z+0.12),Vector3(panel_w+0.14,0.095,0.26))
			# Side service panels make the identity visible from the camera.
			var side_x: float = s*(w*0.5+0.045)
			kit.piece(accent,Vector3(side_x,h-0.42,0),Vector3(0.075,0.44,d-0.20))
			kit.piece("dark",Vector3(side_x,1.65,-d*0.23),Vector3(0.09,0.78,1.30))
			for j in range(6): kit.piece("metal",Vector3(side_x+s*0.06,1.35+j*0.12,-d*0.23),Vector3(0.075,0.065,1.22))
		if id in ["pharmacy","first_aid"]:
			var x: float = -span*0.40
			kit.piece("trim",Vector3(x,board_y,z+0.23),Vector3(0.38,0.13,0.035))
			kit.piece("trim",Vector3(x,board_y,z+0.23),Vector3(0.13,0.38,0.035))
		var sign_text: String = Sites.profile(data).get("sign","")
		if not sign_text.is_empty(): kit.sign_text(sign_text,Vector3(0,board_y,z+0.23),span*0.74,0.34)
	kit.set_meta("public_identity",id)

static func church(kit,p: Dictionary) -> void:
	# The pilot's tower and nave occupy different heights, unlike a box shop.
	var w: float = p.width
	var d: float = p.depth
	var h: float = p.height
	var nave: float = h*0.57*0.74
	var z: float = d*0.5+0.045
	kit.piece("stone",Vector3(0,nave-0.16,z),Vector3(w,0.20,0.15))
	for s in [-1.0,1.0]:
		var x: float = s*(w*0.5+0.035)
		kit.piece("stone",Vector3(x,nave-0.16,0),Vector3(0.12,0.20,d))
		for j in range(2):
			var at: float = -d*0.28+j*d*0.47
			kit.arch_window(Vector3(x,1.65,at),1.12,1.52,s*PI*0.5)
			kit.piece("stone",Vector3(x+s*0.025,1.92,at-d*0.095),Vector3(0.16,3.60,0.29))
		kit.piece("stone",Vector3(x,0.18,0),Vector3(0.13,0.36,d))
	# An arch over the existing door, with no solid across its opening.
	kit.arch_ring(Vector3(0,p.door.y,z+0.025),p.door.x*0.5+0.06,0.19,0.0)
	kit.piece("stone",Vector3(0,p.door.y+1.28,z+0.02),Vector3(0.34,0.18,0.10))
	kit.piece("dark",Vector3(0,p.door.y+0.48,z+0.18),Vector3(1.55,0.32,0.09))
	kit.sign_text("IGLESIA",Vector3(0,p.door.y+0.48,z+0.24),1.42,0.22)
	var tx: float = -w*0.38
	var tz: float = d*0.38+d*0.12+0.04
	var tower_w: float = w*0.24
	for y in [h-0.74,h-3.0]:
		kit.piece("stone",Vector3(tx,y,tz),Vector3(tower_w+0.12,0.18,0.14))
	kit.arch_window(Vector3(tx,h-3.0,tz),tower_w*0.44,1.15,0.0)
	for j in range(5): kit.piece("metal",Vector3(tx,h-2.86+j*0.18,tz+0.10),Vector3(tower_w*0.36,0.055,0.085))
