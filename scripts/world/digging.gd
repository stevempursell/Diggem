class_name Digging
extends RefCounted
## Terrain edits that move material, shared by the hand tools and the drill rig.
## Each one works out what was in the rock before it changes the terrain, so
## what you get matches what you removed, voxel by voxel (1 voxel = 1 m3).


## One cubic metre of ore rock yields this many units (design doc). Rock comes
## out as 1 unit of rubble per cubic metre.
const ORE_PER_M3 := 10

## Cubic metres of solid ground the last bite removed.
static var last_volume := 0.0

enum { OK, UNLOADED, BLOCKED }

## Why the last bite did or didn't happen: OK, UNLOADED (terrain there isn't
## loaded, so nothing is known about it) or BLOCKED (it would undermine
## something built).
static var last_status := OK
## Set by the factory: guard.call(center, radius, ignore) is true when a sphere
## would cut into the ground holding up a machine or the lander.
static var guard: Callable


## Removes a sphere of terrain and returns item id -> count of what was in it.
## `ignore` is a machine whose own footing may be cut (a drill rig's face).
static func bite(vt: VoxelTool, center: Vector3, radius: float, ignore: Object = null) -> Dictionary:
	var got := {}
	var r2 := radius * radius
	var lo := Vector3i((center - Vector3.ONE * radius).floor())
	var hi := Vector3i((center + Vector3.ONE * radius).ceil())
	if not vt.is_area_editable(AABB(Vector3(lo), Vector3(hi - lo))):
		last_status = UNLOADED
		last_volume = 0
		return got
	if guard.is_valid() and guard.call(center, radius, ignore):
		last_status = BLOCKED
		last_volume = 0
		return got
	last_status = OK
	var total := 0
	for x in range(lo.x, hi.x + 1):
		for y in range(lo.y, hi.y + 1):
			for z in range(lo.z, hi.z + 1):
				var p := Vector3(x, y, z)
				if p.distance_squared_to(center) > r2:
					continue
				if vt.get_voxel_f(Vector3i(x, y, z)) >= 0.0:
					continue
				var id := Geology.material_at(p)
				got[id] = got.get(id, 0) + (1 if id == &"rock" else ORE_PER_M3)
				total += 1
	vt.mode = VoxelTool.MODE_REMOVE
	vt.do_sphere(center, radius)
	last_volume = total
	GameState.terrain_consumed += total
	OreCrystals.ground_changed(center, radius)
	return got


## Wears terrain away smoothly instead of punching a hole: a partial-strength
## carve around `center`. The volume removed is measured from how much each
## voxel's density changed, so it is continuous, and the yield is paid out
## from running fractions so it stays exact however small the steps are.
## Sets last_status and last_volume (cubic metres, fractional) like bite().
static var _frac := {}

static func erode(vt: VoxelTool, center: Vector3, radius: float, strength: float, ignore: Object = null) -> Dictionary:
	var got := {}
	var lo := Vector3i((center - Vector3.ONE * (radius + 1.0)).floor())
	var hi := Vector3i((center + Vector3.ONE * (radius + 1.0)).ceil())
	last_volume = 0.0
	if not vt.is_area_editable(AABB(Vector3(lo), Vector3(hi - lo))):
		last_status = UNLOADED
		return got
	if guard.is_valid() and guard.call(center, radius, ignore):
		last_status = BLOCKED
		return got
	last_status = OK
	# Raise the distance field inside the sphere, most at the middle, so the
	# surface sinks a little each call. (The library's soft sphere stalls at
	# the surface layer, so this is done by hand.)
	vt.channel = VoxelBuffer.CHANNEL_SDF
	for x in range(lo.x, hi.x + 1):
		for y in range(lo.y, hi.y + 1):
			for z in range(lo.z, hi.z + 1):
				var v := Vector3i(x, y, z)
				var dist := Vector3(v).distance_to(center)
				if dist >= radius:
					continue
				var old := vt.get_voxel_f(v)
				if old >= 2.0:
					continue
				var w := 1.0 - dist / radius
				w = w * w * (3.0 - 2.0 * w)
				var nv := minf(old + strength * w, 2.0)
				vt.set_voxel_f(v, nv)
				var d := _occupancy(old) - _occupancy(nv)
				if d <= 0.0:
					continue
				last_volume += d
				var id := Geology.material_at(Vector3(v))
				var f: float = _frac.get(id, 0.0) + d * (1.0 if id == &"rock" else float(ORE_PER_M3))
				var n := int(f)
				_frac[id] = f - n
				if n > 0:
					got[id] = got.get(id, 0) + n
	GameState.terrain_consumed += last_volume
	OreCrystals.ground_changed(center, radius)
	return got


## How full a voxel is (0 to 1) from its signed distance in voxels.
static func _occupancy(sdf: float) -> float:
	return clampf(0.5 - sdf, 0.0, 1.0)


## Levels a rectangle of ground to height `level`: cuts away everything above
## it and fills holes below it with up to `fill_budget` voxels of rock.
## Returns {"got": {item: count}, "filled": int}.
static func grade(vt: VoxelTool, rect_min: Vector2i, rect_max: Vector2i, level: int, fill_budget: int) -> Dictionary:
	var got := {}
	var cut_lo := Vector3i(rect_min.x, level, rect_min.y)
	var cut_hi := Vector3i(rect_max.x, level + 6, rect_max.y)
	var fill_lo := Vector3i(rect_min.x, level - 3, rect_min.y)
	var fill_hi := Vector3i(rect_max.x, level - 1, rect_max.y)
	if not vt.is_area_editable(AABB(Vector3(fill_lo), Vector3(cut_hi - fill_lo))):
		return {"got": got, "filled": 0}
	var cut := 0
	var holes := 0
	for x in range(rect_min.x, rect_max.x + 1):
		for z in range(rect_min.y, rect_max.y + 1):
			for y in range(cut_lo.y, cut_hi.y + 1):
				if vt.get_voxel_f(Vector3i(x, y, z)) < 0.0:
					var id := Geology.material_at(Vector3(x, y, z))
					got[id] = got.get(id, 0) + (1 if id == &"rock" else ORE_PER_M3)
					cut += 1
			for y in range(fill_lo.y, fill_hi.y + 1):
				if vt.get_voxel_f(Vector3i(x, y, z)) >= 0.0:
					holes += 1
	if cut > 0:
		vt.mode = VoxelTool.MODE_REMOVE
		vt.do_box(cut_lo, cut_hi)
	var filled := 0
	if holes > 0 and holes <= fill_budget:
		vt.mode = VoxelTool.MODE_ADD
		vt.do_box(fill_lo, fill_hi)
		filled = holes
	GameState.terrain_consumed += cut
	var mid := (Vector3(cut_lo) + Vector3(cut_hi)) * 0.5
	OreCrystals.ground_changed(mid, (Vector3(cut_hi) - Vector3(cut_lo)).length() * 0.5 + 1.0)
	return {"got": got, "filled": filled, "holes": holes}


## Adds a lump of rock, for spoil heaps and the grader's fill.
static func add_lump(vt: VoxelTool, center: Vector3, radius: float) -> void:
	vt.mode = VoxelTool.MODE_ADD
	vt.do_sphere(center, radius)
