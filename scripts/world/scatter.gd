class_name Scatter
extends RefCounted
## Loose rock on the ground, like the debris in the concept art: pebbles on
## open ground and boulders on slopes. Voxel Tools' instancer places them from
## the terrain mesh and drops them when the ground under them is dug away.
## Purely visual: no collision.


static func build(terrain: VoxelTerrain) -> VoxelInstancer:
	var lib := VoxelInstanceLibrary.new()
	var rock_mat := StandardMaterial3D.new()
	rock_mat.vertex_color_use_as_albedo = true
	rock_mat.vertex_color_is_srgb = true
	rock_mat.roughness = 1.0

	var pebbles := _item(_rock_mesh(11, 0.35, 0.3), rock_mat, 0.11, 0.3, 1.3)
	pebbles.generator.max_slope_degrees = 35.0
	lib.add_item(0, pebbles)

	var boulders := _item(_rock_mesh(5, 1.0, 0.32), rock_mat, 0.006, 0.8, 2.2)
	boulders.generator.min_slope_degrees = 10.0
	boulders.generator.max_slope_degrees = 50.0
	boulders.generator.offset_along_normal = -0.35
	lib.add_item(1, boulders)

	# Rubble: fist-to-head sized broken rock, the bulk of the debris field.
	var rubble := _item(_rock_mesh(23, 0.55, 0.38), rock_mat, 0.03, 0.5, 1.5)
	rubble.generator.max_slope_degrees = 45.0
	rubble.generator.offset_along_normal = -0.2
	lib.add_item(2, rubble)

	var inst := VoxelInstancer.new()
	inst.name = "Scatter"
	inst.library = lib
	terrain.add_child(inst)
	return inst


static func _item(mesh: Mesh, mat: Material, density: float, min_scale: float, max_scale: float) -> VoxelInstanceLibraryMultiMeshItem:
	var item := VoxelInstanceLibraryMultiMeshItem.new()
	item.mesh = mesh
	item.material_override = mat
	item.lod_index = 0
	item.cast_shadow = RenderingServer.SHADOW_CASTING_SETTING_ON
	var gen := VoxelInstanceGenerator.new()
	gen.density = density
	gen.min_scale = min_scale
	gen.max_scale = max_scale
	gen.random_rotation = true
	gen.vertical_alignment = 0.3
	gen.offset_along_normal = -0.1
	item.generator = gen
	return item


## A flat-shaded lump, tinted like the terrain's rock with a violet underside.
static func _rock_mesh(seed_value: int, radius: float, rough: float) -> Mesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 1.5
	sphere.radial_segments = 7
	sphere.rings = 4
	var arrays := sphere.get_mesh_arrays()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	# Push each distinct position by the same amount, so the lump stays closed.
	var moved := {}
	for i in verts.size():
		var key := Vector3i((verts[i] * 1000.0).round())
		if not moved.has(key):
			moved[key] = verts[i] * (1.0 + rng.randf_range(-rough, rough))
		verts[i] = moved[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for t in range(0, idx.size(), 3):
		var a := verts[idx[t]]
		var b := verts[idx[t + 1]]
		var c := verts[idx[t + 2]]
		var n := (b - a).cross(c - a).normalized()
		var top := clampf(n.y * 0.5 + 0.5, 0.0, 1.0)
		var col := Color(0.2, 0.19, 0.23).lerp(Color(0.4, 0.35, 0.31), top) * rng.randf_range(0.9, 1.08)
		col.a = 1.0
		st.set_color(col)
		st.set_normal(-n)
		for v in [a, b, c]:
			st.add_vertex(v)
	return st.commit()
