extends RefCounted
## Shared sculpted canopy: an asymmetric silhouette with baked tonal facets.
## No per-tree geometry, no changes to tree collision or saved resource IDs.
static func crown(seed_value: int) -> ArrayMesh:
	var source = SphereMesh.new()
	source.radius = 0.5
	source.height = 1.0
	source.radial_segments = 14
	source.rings = 8
	var arrays: Array = source.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colors = PackedColorArray()
	var noise = FastNoiseLite.new()
	noise.seed = seed_value
	noise.frequency = 1.7
	noise.fractal_octaves = 2
	for i in range(vertices.size()):
		var n: Vector3 = vertices[i].normalized()
		var broad: float = noise.get_noise_3d(n.x*2.0,n.y*2.0,n.z*2.0)
		var lobes: float = sin(n.x*7.0+n.y*3.0)*cos(n.z*6.0-n.y*2.0)
		vertices[i] *= 1.0+broad*0.30+lobes*0.12
		vertices[i].x += 0.07*n.y
		var tone: float = clampf(0.80+n.y*0.17+broad*0.30+lobes*0.07,0.48,1.0)
		colors.append(Color(tone,tone,tone*0.94))
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_COLOR] = colors
	var result = ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return result
