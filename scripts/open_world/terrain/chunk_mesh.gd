extends RefCounted
## Pure geometry builder. Heights and normals are sampled in world space;
## vertices remain local to the chunk for future floating-origin support.
const Profile = preload("res://scripts/open_world/generation/finite_world.gd")
const Grid = preload("res://scripts/open_world/core/chunk_coordinates.gd")
const HeightField = preload("res://scripts/open_world/terrain/height_field.gd")
const BiomeField = preload("res://scripts/open_world/generation/biome_field.gd")
const RoadNetwork = preload("res://scripts/open_world/generation/road_network.gd")
const GrassCoverage = preload("res://scripts/open_world/terrain/grass_coverage.gd")
const Grade=preload("res://scripts/open_world/terrain/foundation_grade.gd")
const SEGMENTS: int = 16
const SPACING: float = Grid.CHUNK_SIZE/SEGMENTS

static func build(field: HeightField,cell: Vector2i,regions: BiomeField = null,roads: RoadNetwork = null,profile: Profile = null,buildings:Array=[]) -> Dictionary:
	if regions==null: regions = BiomeField.new(field.world_seed)
	if roads==null: roads = RoadNetwork.new(field.world_seed)
	var colors = PackedColorArray()
	var growth_field := GrassCoverage.field(field.world_seed)
	var vertices = PackedVector3Array()
	var normals = PackedVector3Array()
	var tangents = PackedFloat32Array()
	var uv = PackedVector2Array()
	var road_uv = PackedVector2Array()
	var vertical: bool = posmod(cell.x,4)==0
	var horizontal: bool = posmod(cell.y,4)==0
	var vx: int = floori(float(cell.x)/4.0)
	var hz: int = floori(float(cell.y)/4.0)
	var indices = PackedInt32Array()
	var origin: Vector2 = Vector2(cell)*Grid.CHUNK_SIZE
	var width: int = SEGMENTS+1
	for z in range(width):
		for x in range(width):
			var local_x: float = x*SPACING
			var local_z: float = z*SPACING
			var wx: float = origin.x+local_x
			var wz: float = origin.y+local_z
			vertices.append(Vector3(local_x,field.height_at(wx,wz),local_z))
			var normal: Vector3 = field.normal_at(wx,wz)
			normals.append(normal)
			# U is +X, V is +Z. Match the normal-map tangent basis across seams.
			var tangent: Vector3 = (Vector3.RIGHT-normal*normal.x).normalized()
			tangents.append_array(PackedFloat32Array([tangent.x,tangent.y,tangent.z,-1.0]))
			var color := regions.color_at(wx,wz)
			if profile!=null: color = color.lerp(profile.tint_at(Vector2(wx,wz)),0.70)
			color.a = GrassCoverage.sample(growth_field,wx,wz)
			colors.append(color)
			# Signed transverse distances allow pixel-sharp road widths and markings.
			# Non-road axes use a constant outside the shoulder to avoid false roads.
			road_uv.append(Vector2(wx-roads.centerline(0,vx,wz) if vertical else 64.0,wz-roads.centerline(1,hz,wx) if horizontal else 64.0))
			# Wrap at 128m, an exact multiple of every surface tile period.
			# Both sides of a chunk boundary sample the same repeated texel.
			uv.append(Vector2(posmod(cell.x,4),posmod(cell.y,4))+Vector2(local_x,local_z)/Grid.CHUNK_SIZE)
	for z in range(SEGMENTS):
		for x in range(SEGMENTS):
			var a: int = z*width+x
			var b: int = a+1
			var c: int = a+width
			var d: int = c+1
			# Godot uses clockwise front faces; this winding faces up.
			indices.append_array(PackedInt32Array([a,b,c,b,d,c]))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TANGENT] = tangents
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_TEX_UV2] = road_uv
	arrays[Mesh.ARRAY_INDEX] = indices
	return Grade.refine({"cell":cell,"origin":origin,"arrays":arrays},field,roads,buildings)

static func to_mesh(data: Dictionary) -> ArrayMesh:
	var result = ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data.arrays)
	return result

static func collision_faces(data: Dictionary) -> PackedVector3Array:
	var faces = PackedVector3Array()
	var vertices: PackedVector3Array = data.arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = data.arrays[Mesh.ARRAY_INDEX]
	faces.resize(indices.size())
	for i in range(indices.size()):
		faces[i] = vertices[indices[i]]
	return faces
