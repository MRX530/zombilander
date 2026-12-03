extends RefCounted
## Shared detailed industrial/street fixtures with real dimensional envelopes.
const MeshKit = preload("res://scripts/open_world/terrain/vehicle_mesh.gd")
static var cache: Dictionary = {}

static func model(kind: String) -> ArrayMesh:
	if cache.has(kind): return cache[kind]
	var g: Dictionary = {}
	match kind:
		"dumpster":
			MeshKit.box(g,"bed",Vector3(0,0.55,0),Vector3(1.60,0.86,0.90))
			MeshKit.box(g,"dark",Vector3(0,1.025,0),Vector3(1.65,0.12,0.95))
			for x in [-0.60,-0.30,0.0,0.30,0.60]:
				MeshKit.box(g,"trim",Vector3(x,0.54,0.465),Vector3(0.065,0.70,0.035))
				MeshKit.box(g,"trim",Vector3(x,1.10,0),Vector3(0.065,0.04,0.85))
			for x in [-0.66,0.66]:
				for z in [-0.32,0.32]: MeshKit.cylinder(g,"rubber",Vector3(x,0.12,z),0.12,0.10,16)
				MeshKit.box(g,"rust",Vector3(x,0.70,0.48),Vector3(0.16,0.09,0.06))
			MeshKit.box(g,"head",Vector3(0,0.71,0.49),Vector3(0.32,0.14,0.015))
		"barrel":
			# Rotated cylinder via explicit surface transformation.
			for y in [0.14,0.45,0.77]:
				var ring := CylinderMesh.new()
				ring.top_radius = 0.325
				ring.bottom_radius = 0.325
				ring.height = 0.055
				ring.radial_segments = 32
				MeshKit.surface(g,"trim").append_from(ring,0,Transform3D(Basis.IDENTITY,Vector3(0,y,0)))
			var drum := CylinderMesh.new()
			drum.top_radius = 0.30
			drum.bottom_radius = 0.30
			drum.height = 0.90
			drum.radial_segments = 32
			MeshKit.surface(g,"rust").append_from(drum,0,Transform3D(Basis.IDENTITY,Vector3(0,0.45,0)))
		"sign":
			MeshKit.box(g,"trim",Vector3(0,1.02,0),Vector3(0.09,2.04,0.09))
			MeshKit.box(g,"dark",Vector3(0,1.91,0),Vector3(0.61,0.62,0.06))
			MeshKit.box(g,"head",Vector3(0,1.91,0.037),Vector3(0.54,0.55,0.015))
			MeshKit.box(g,"dark",Vector3(0,1.91,0.047),Vector3(0.35,0.06,0.012))
			for y in [1.65,2.16]: MeshKit.box(g,"rim",Vector3(0,y,0.05),Vector3(0.03,0.03,0.015))
		"pole":
			MeshKit.box(g,"trim",Vector3(0,2.68,0),Vector3(0.17,5.35,0.17))
			MeshKit.box(g,"bed",Vector3(0,0.18,0),Vector3(0.32,0.36,0.32))
			MeshKit.box(g,"dark",Vector3(0,1.05,0.10),Vector3(0.10,0.28,0.045))
			MeshKit.box(g,"trim",Vector3(0.40,5.28,0),Vector3(0.90,0.10,0.10))
			MeshKit.box(g,"dark",Vector3(0.83,5.25,0),Vector3(0.35,0.16,0.24))
			MeshKit.box(g,"head",Vector3(0.83,5.16,0),Vector3(0.27,0.045,0.19))
		_: return null
	var result: ArrayMesh = MeshKit.commit(g,0)
	cache[kind] = result
	return result

static func fit(kind: String,size: Vector3) -> MeshInstance3D:
	var mesh: ArrayMesh = model(kind)
	if mesh==null: return null
	var node := MeshInstance3D.new()
	node.mesh = mesh
	var bounds: AABB = mesh.get_aabb()
	var factor: Vector3 = size/bounds.size
	if kind in ["pole","sign"]: factor = Vector3.ONE*size.y/bounds.size.y
	node.scale = factor
	node.position = -Vector3(0.0 if kind in ["pole","sign"] else bounds.get_center().x,bounds.position.y,bounds.get_center().z)*factor
	return node
