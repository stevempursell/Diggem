class_name TerrainBuilder
extends RefCounted
## Builds the smooth, carvable planet surface: a VoxelTerrain with a
## Transvoxel (smooth) mesher, fed by a generator graph made in code.
##
## Shape of the land: a flat landing site around the origin, then rolling
## ground broken into terraces and mesas, with 3D noise for cliffs and overhangs.

const VIEW_DISTANCE := 160
const MAX_VIEW_DISTANCE := 256
const SPAWN_FLAT_RADIUS := 16.0
const SPAWN_BLEND := 40.0
## Height of each step of the quarry wall east of the landing site.
const WALL_STEP := 9.0


static func build(seed: int = 1337) -> VoxelTerrain:
	var terrain := VoxelTerrain.new()
	terrain.name = "Terrain"
	terrain.generator = _make_generator(seed)
	var mesher := VoxelMesherTransvoxel.new()
	terrain.mesher = mesher
	terrain.max_view_distance = MAX_VIEW_DISTANCE
	terrain.generate_collisions = true
	# The playable band is ~100 m above and below the landing site.
	terrain.bounds = AABB(Vector3(-100000, -112, -100000), Vector3(200000, 224, 200000))
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/terrain.gdshader")
	Geology.apply_to_material(mat)
	terrain.material_override = mat
	return terrain


static func _noise(seed: int, period: float, octaves: int, fractal: int) -> ZN_FastNoiseLite:
	var n := ZN_FastNoiseLite.new()
	n.seed = seed
	n.noise_type = ZN_FastNoiseLite.TYPE_OPEN_SIMPLEX_2
	n.period = period
	n.fractal_octaves = octaves
	n.fractal_type = fractal
	return n


static func _make_generator(seed: int) -> VoxelGeneratorGraph:
	var g := VoxelGeneratorGraph.new()
	var f: VoxelGraphFunction = g.get_main_function()
	var x := f.create_node(VoxelGraphFunction.NODE_INPUT_X, Vector2(0, 0))
	var y := f.create_node(VoxelGraphFunction.NODE_INPUT_Y, Vector2(0, 100))
	var z := f.create_node(VoxelGraphFunction.NODE_INPUT_Z, Vector2(0, 200))

	var hills := f.create_node(VoxelGraphFunction.NODE_FAST_NOISE_2D, Vector2(200, 0))
	f.set_node_param(hills, 0, _noise(seed, 260.0, 4, ZN_FastNoiseLite.FRACTAL_FBM))
	f.add_connection(x, 0, hills, 0)
	f.add_connection(z, 0, hills, 1)

	var ridges := f.create_node(VoxelGraphFunction.NODE_FAST_NOISE_2D, Vector2(200, 150))
	f.set_node_param(ridges, 0, _noise(seed + 7, 140.0, 3, ZN_FastNoiseLite.FRACTAL_RIDGED))
	f.add_connection(x, 0, ridges, 0)
	f.add_connection(z, 0, ridges, 1)

	var rough := f.create_node(VoxelGraphFunction.NODE_FAST_NOISE_3D, Vector2(200, 300))
	f.set_node_param(rough, 0, _noise(seed + 13, 34.0, 2, ZN_FastNoiseLite.FRACTAL_FBM))
	f.add_connection(x, 0, rough, 0)
	f.add_connection(y, 0, rough, 1)
	f.add_connection(z, 0, rough, 2)

	# Crags: metre-scale lumps and hollows, so wild ground is broken, not smooth.
	var crag := f.create_node(VoxelGraphFunction.NODE_FAST_NOISE_3D, Vector2(200, 450))
	f.set_node_param(crag, 0, _noise(seed + 21, 9.0, 3, ZN_FastNoiseLite.FRACTAL_FBM))
	f.add_connection(x, 0, crag, 0)
	f.add_connection(y, 0, crag, 1)
	f.add_connection(z, 0, crag, 2)

	# Cuts: winding trenches that drop in steps, like worked-out pits.
	var cuts := f.create_node(VoxelGraphFunction.NODE_FAST_NOISE_2D, Vector2(200, 600))
	f.set_node_param(cuts, 0, _noise(seed + 31, 110.0, 2, ZN_FastNoiseLite.FRACTAL_RIDGED))
	f.add_connection(x, 0, cuts, 0)
	f.add_connection(z, 0, cuts, 1)

	# k is 0 on the landing site and 1 out in the wilds.
	var expr := f.create_node(VoxelGraphFunction.NODE_EXPRESSION, Vector2(400, 100))
	var k := "clamp((sqrt(x*x + z*z) - %.1f) / %.1f, 0.0, 1.0)" % [SPAWN_FLAT_RADIUS, SPAWN_BLEND]
	var h := "(hills * 26.0 + ridges * 9.0 + 4.0 - clamp((cuts - 0.45) * 3.5, 0.0, 1.0) * 13.0)"
	var terraced := "lerp(%s, stepify(%s, 4.0), 0.8)" % [h, h]
	# A two-step quarry wall just east of the landing site, so the first thing
	# you see is a tall cut face with ore veins running across it.
	var span := "clamp((44.0 - abs(z - 4.0)) / 10.0, 0.0, 1.0) * clamp((80.0 - x) / 12.0, 0.0, 1.0)"
	var wall := "(%.1f * clamp((x - 27.0) / 2.5, 0.0, 1.0) + %.1f * clamp((x - 36.0) / 2.5, 0.0, 1.0) + rough * 1.6 * clamp((x - 26.0) / 4.0, 0.0, 1.0)) * %s" % [WALL_STEP, WALL_STEP, span]
	f.set_node_param(expr, 0, "y - %s * (%s + rough * 3.5) - %s * %s * crag * 2.2 - %s" % [k, terraced, k, k, wall])
	f.set_expression_node_inputs(expr, PackedStringArray(["x", "y", "z", "hills", "ridges", "rough", "crag", "cuts"]))
	f.add_connection(x, 0, expr, 0)
	f.add_connection(y, 0, expr, 1)
	f.add_connection(z, 0, expr, 2)
	f.add_connection(hills, 0, expr, 3)
	f.add_connection(ridges, 0, expr, 4)
	f.add_connection(rough, 0, expr, 5)
	f.add_connection(crag, 0, expr, 6)
	f.add_connection(cuts, 0, expr, 7)

	var out := f.create_node(VoxelGraphFunction.NODE_OUTPUT_SDF, Vector2(600, 100))
	f.add_connection(expr, 0, out, 0)
	var result := g.compile()
	if not result.get("success", false):
		push_error("Terrain graph failed to compile: %s" % result)
	return g
