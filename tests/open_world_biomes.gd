extends SceneTree
const BiomeField = preload("res://scripts/open_world/generation/biome_field.gd")
const HeightField = preload("res://scripts/open_world/terrain/height_field.gd")
const Builder = preload("res://scripts/open_world/terrain/chunk_mesh.gd")
const Generator = preload("res://scripts/open_world/generation/chunk_generator.gd")
const TerrainChunk = preload("res://scripts/open_world/terrain/terrain_chunk.gd")
var checks: int = 0
var failures: int = 0
func check(ok: bool,label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+label)
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var regions = BiomeField.new(194)
	var same = BiomeField.new(194)
	var different = BiomeField.new(195)
	var seen: Dictionary = {}
	var valid: bool = true
	var deterministic: bool = true
	var distinct: bool = false
	var smooth: bool = true
	for x in range(-1000,1001,64):
		for z in range(-1000,1001,64):
			var data: Dictionary = regions.describe(x,z)
			var weights: Vector3 = data.weights
			seen[data.biome] = true
			if not weights.is_finite() or minf(weights.x,minf(weights.y,weights.z))<0.0 or not is_equal_approx(weights.x+weights.y+weights.z,1.0):
				valid = false
			if data.vegetation_density<0.0 or data.vegetation_density>1.0 or data.structure_suitability<0.0 or data.structure_suitability>1.0:
				valid = false
			if data!=same.describe(x,z): deterministic = false
			if data!=different.describe(x,z): distinct = true
			if weights.distance_to(regions.weights_at(x+0.1,z))>0.05: smooth = false
	check(valid,"normalized biome weights and bounded suitability")
	check(seen.size()==3,"all three regions occur")
	check(deterministic and distinct,"seed reproducibility and diversity")
	check(smooth,"continuous regional transition")
	var cell = Vector2i(-2,3)
	var generated: Dictionary = Generator.generate(194,cell)
	var center: Vector2 = (Vector2(cell)+Vector2(0.5,0.5))*32.0
	check(generated.region==regions.describe(center.x,center.y) and generated.biome==generated.region.biome,"generator uses regional metadata")
	# Verify the population random stream remains compatible with pre-biome saves.
	var rng = RandomNumberGenerator.new()
	rng.seed = hash([194,cell.x,cell.y])
	rng.randi_range(0,2)
	var expected: int = rng.randi_range(0,5) if generated.road else rng.randi_range(0,2)
	var stable: bool = generated.zombies.size()==expected
	for i in range(expected):
		var id: String = "%d:%d:%d" % [cell.x,cell.y,i]
		var pos: Vector2 = Vector2(cell)*32.0+Vector2(rng.randf_range(2.0,30.0),rng.randf_range(2.0,30.0))
		if not generated.zombies.has(id) or generated.zombies[id].position!=pos: stable = false
	check(stable,"legacy population stream unchanged")
	var field = HeightField.new(194)
	var a: Dictionary = Builder.build(field,Vector2i(-1,-1),regions)
	var east: Dictionary = Builder.build(field,Vector2i(0,-1),regions)
	var south: Dictionary = Builder.build(field,Vector2i(-1,0),regions)
	var colors: PackedColorArray = a.arrays[Mesh.ARRAY_COLOR]
	var ec: PackedColorArray = east.arrays[Mesh.ARRAY_COLOR]
	var sc: PackedColorArray = south.arrays[Mesh.ARRAY_COLOR]
	var width: int = Builder.SEGMENTS+1
	var seams: bool = colors.size()==289
	for i in range(width):
		if not colors[i*width+width-1].is_equal_approx(ec[i*width]) or not colors[(width-1)*width+i].is_equal_approx(sc[i]):
			seams = false
	check(seams,"continuous vertex colors on chunk boundaries")
	var material: ShaderMaterial = TerrainChunk.biome_material()
	check(material.shader!=null and material.get_shader_parameter("soil_detail") is Texture2D and material.get_shader_parameter("asphalt_detail") is Texture2D,"terrain shader has shared surface textures")
	check(TerrainChunk.biome_material()==TerrainChunk.biome_material(),"shared terrain material")
	print("Open world biomes: %d checks, %d failures" % [checks,failures])
	quit(0 if failures==0 else 1)
