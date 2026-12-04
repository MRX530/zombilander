extends RefCounted
## Shared tropical palm crown, 9 curved fronds, no per-tree mesh allocation.
static func build() -> ArrayMesh:
	var tool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for leaf in range(9):
		var angle: float = float(leaf)*TAU/9.0
		var direction = Vector3(cos(angle),0,sin(angle))
		var side = Vector3(-sin(angle),0,cos(angle))
		for i in range(4):
			var t0: float = float(i)/4.0
			var t1: float = float(i+1)/4.0
			var a: Vector3 = direction*0.62*t0+Vector3.UP*(0.14*sin(PI*t0)-0.15*t0*t0)
			var b: Vector3 = direction*0.62*t1+Vector3.UP*(0.14*sin(PI*t1)-0.15*t1*t1)
			var wa: float = 0.095*maxf(0.05,sin(PI*t0))
			var wb: float = 0.095*maxf(0.005,sin(PI*t1))
			for sign_value in [-1.0,1.0]:
				var ap: Vector3 = a+side*wa*sign_value-Vector3.UP*wa*0.42
				var bp: Vector3 = b+side*wb*sign_value-Vector3.UP*wb*0.42
				for point in [a,ap,b,b,ap,bp]:
					tool.set_uv(Vector2(point.dot(side)*4.0+0.5,point.dot(direction)*1.5))
					tool.add_vertex(point)
	tool.generate_normals()
	return tool.commit()
