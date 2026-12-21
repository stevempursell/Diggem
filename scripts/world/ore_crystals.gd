class_name OreCrystals
extends Node3D
## Ore shows as clusters of crystals growing out of the rock wherever a vein
## meets open air: real geometry that catches the light, instead of colour
## painted on the terrain. Where the ore lies is still Geology's job; this only
## dresses the surface near the player, a cell at a time, and pulls crystals
## off when the rock under them is dug away.

const CELL := 8
const RADIUS := 44.0
## Voxel reads allowed per frame, so walking about never hitches.
const BUDGET := 2500
## Share of exposed ore voxels that get a cluster.
const DENSITY := 0.32

var vt: VoxelTool
var target: Node3D

var _cells := {}          # Vector3i -> {"mmi": MultiMeshInstance3D, "anchors": PackedVector3Array}
var _queue: Array[Vector3i] = []
var _scan: Dictionary = {}  # cell being scanned: key, index, found
var _mesh: Mesh
var _mat: ShaderMaterial
var _last_center := Vector3i(1 << 20, 0, 0)
## Cells that were dug into, and when: they are dressed again once the
## digging there has paused, with small crystals studding the fresh cut.
var _dirty := {}
var _fresh := {}

static var _instance: OreCrystals


func _ready() -> void:
	_instance = self
	top_level = true
	_mesh = _cluster_mesh()
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/crystal.gdshader")


func _exit_tree() -> void:
	if _instance == self:
		_instance = null


## Digging calls this: crystals whose rock is gone fall away.
static func ground_changed(center: Vector3, radius: float) -> void:
	if _instance:
		_instance._clear_near(center, radius + 1.2)


func _process(_delta: float) -> void:
	if target == null or vt == null:
		return
	var here := Vector3i((target.global_position / CELL).floor())
	if here != _last_center:
		_last_center = here
		_refresh(here)
	var now := Time.get_ticks_msec()
	for k in _dirty.keys():
		if now - _dirty[k] > 900:
			_dirty.erase(k)
			var old := {}
			if _cells.has(k):
				for a in _cells[k].anchors:
					old[Vector3i((a * 8.0).round())] = true
				if _cells[k].mmi:
					(_cells[k].mmi as Node).queue_free()
				_cells.erase(k)
			_fresh[k] = old
			_queue.push_front(k)
	var budget := BUDGET
	while budget > 0:
		if _scan.is_empty():
			if _queue.is_empty():
				return
			var key: Vector3i = _queue.pop_front()
			if _cells.has(key):
				continue
			_scan = {"key": key, "i": 0, "found": PackedVector3Array(), "normals": PackedVector3Array(), "ids": PackedStringArray()}
			if not vt.is_area_editable(AABB(Vector3(key * CELL), Vector3.ONE * CELL)):
				# Ground not loaded yet: come back to it, and stop for this frame.
				_scan = {}
				_queue.append(key)
				return
			if not _worth_scanning(key):
				budget -= 27
				_finish_cell()
				continue
		budget -= _scan_some(budget)


## Queue the cells around the player nearest first; drop far ones.
func _refresh(here: Vector3i) -> void:
	var r := int(ceil(RADIUS / CELL))
	var want: Array[Vector3i] = []
	for x in range(-r, r + 1):
		for y in range(-2, 3):
			for z in range(-r, r + 1):
				var k := here + Vector3i(x, y, z)
				if Vector3(x, y * 2.0, z).length() * CELL <= RADIUS and not _cells.has(k):
					want.append(k)
	want.sort_custom(func(a, b): return (a - here).length_squared() < (b - here).length_squared())
	_queue = want
	for k in _cells.keys():
		if Vector3(k - here).length() * CELL > RADIUS + CELL * 2:
			if _cells[k].mmi:
				(_cells[k].mmi as Node).queue_free()
			_cells.erase(k)


## A cell only matters if the surface passes through it.
func _worth_scanning(key: Vector3i) -> bool:
	var base := key * CELL
	var neg := false
	var pos := false
	for x in [0, 4, 8]:
		for y in [0, 4, 8]:
			for z in [0, 4, 8]:
				var d := vt.get_voxel_f(base + Vector3i(x, y, z))
				neg = neg or d < 1.5
				pos = pos or d > -1.5
	return neg and pos


func _scan_some(budget: int) -> int:
	var key: Vector3i = _scan.key
	var base := key * CELL
	var used := 0
	var n := CELL * CELL * CELL
	while _scan.i < n and used < budget:
		var i: int = _scan.i
		_scan.i = i + 1
		used += 1
		var v := base + Vector3i(i % CELL, (i / CELL) % CELL, i / (CELL * CELL))
		var d := vt.get_voxel_f(v)
		# Just inside the rock, at the surface.
		if d > 0.02 or d < -0.95:
			continue
		if _hash(v) > DENSITY:
			continue
		var id := Geology.material_at(Vector3(v))
		used += 1
		if id == &"rock":
			continue
		var g := Vector3(
			vt.get_voxel_f(v + Vector3i(1, 0, 0)) - vt.get_voxel_f(v - Vector3i(1, 0, 0)),
			vt.get_voxel_f(v + Vector3i(0, 1, 0)) - vt.get_voxel_f(v - Vector3i(0, 1, 0)),
			vt.get_voxel_f(v + Vector3i(0, 0, 1)) - vt.get_voxel_f(v - Vector3i(0, 0, 1)))
		used += 6
		if g.length() < 0.01:
			continue
		var nrm := g.normalized()
		# Sit the cluster's root on the surface, which lies -d along the normal.
		var root := Vector3(v) + nrm * (-d - 0.15)
		_scan.found.append(root)
		_scan.normals.append(nrm)
		_scan.ids.append(String(id))
		# Half of them get a smaller neighbour beside them, so veins look crusted.
		var h2 := _hash(v + Vector3i(17, 5, 29))
		if h2 < 0.3:
			var side := nrm.cross(Vector3(0.3, 0.9, 0.2)).normalized().rotated(nrm, h2 * 40.0)
			_scan.found.append(root + side * lerpf(0.3, 0.55, h2))
			_scan.normals.append((nrm + side * 0.4).normalized())
			_scan.ids.append(String(id))
	if _scan.i >= n:
		_finish_cell()
	return maxi(used, 1)


func _finish_cell() -> void:
	var key: Vector3i = _scan.key
	var found: PackedVector3Array = _scan.get("found", PackedVector3Array())
	var normals: PackedVector3Array = _scan.get("normals", PackedVector3Array())
	var ids: PackedStringArray = _scan.get("ids", PackedStringArray())
	_scan = {}
	# After a dig, clusters that were already there keep their size; ones on
	# newly cut rock come in small.
	var was: Dictionary = _fresh.get(key, {})
	var redress := _fresh.has(key)
	_fresh.erase(key)
	if found.is_empty():
		_cells[key] = {"mmi": null, "anchors": PackedVector3Array()}
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _mesh
	mm.instance_count = found.size()
	for j in found.size():
		var nrm := normals[j]
		var h := _hash(Vector3i(found[j] * 7.0))
		# Point out of the rock, leaning a little, spun at random.
		var y := (nrm + Vector3(h - 0.5, 0.0, 0.5 - h) * 0.5).normalized()
		var x := y.cross(Vector3(0.37, 0.11, 0.92)).normalized()
		var basis := Basis(x, y, x.cross(y)).rotated(y, h * TAU)
		var hs := _hash(Vector3i(found[j] * 13.0))
		var size := lerpf(0.45, 1.7, hs * hs) * (0.5 if redress and not was.has(Vector3i((found[j] * 8.0).round())) else 1.0)
		mm.set_instance_transform(j, Transform3D(basis.scaled(Vector3.ONE * size), found[j]))
		var c := Db.item_color(StringName(ids[j]))
		c.a = 0.0
		for o in Db.ores:
			if o.item_id == StringName(ids[j]):
				c.a = o.glow
		mm.set_instance_color(j, c)
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = _mat
	add_child(mmi)
	_cells[key] = {"mmi": mmi, "anchors": found}


func _hash(v: Vector3i) -> float:
	var h := v.x * 374761393 + v.y * 668265263 + v.z * 2147483647
	h = (h ^ (h >> 13)) * 1274126177
	h = h ^ (h >> 16)
	return float(absi(h) % 10007) / 10007.0


func _clear_near(center: Vector3, radius: float) -> void:
	var r2 := radius * radius
	var k0 := Vector3i(((center - Vector3.ONE * radius) / CELL).floor())
	var k1 := Vector3i(((center + Vector3.ONE * radius) / CELL).floor())
	for x in range(k0.x, k1.x + 1):
		for y in range(k0.y, k1.y + 1):
			for z in range(k0.z, k1.z + 1):
				var k := Vector3i(x, y, z)
				_dirty[k] = Time.get_ticks_msec()
				if not _cells.has(k) or _cells[k].mmi == null:
					continue
				var mm: MultiMesh = _cells[k].mmi.multimesh
				var anchors: PackedVector3Array = _cells[k].anchors
				for j in anchors.size():
					if anchors[j].distance_squared_to(center) < r2:
						mm.set_instance_transform(j, Transform3D(Basis().scaled(Vector3.ZERO), anchors[j]))


## A cluster of five pointed hexagonal crystals splaying out from a root,
## flat shaded. +Y is out of the rock.
static func _cluster_mesh() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var specs := [
		[Vector3(0, 0, 0), Vector3(0, 1, 0), 0.16, 0.95],
		[Vector3(0.12, 0, 0.05), Vector3(0.45, 1, 0.1), 0.11, 0.6],
		[Vector3(-0.1, 0, 0.08), Vector3(-0.5, 1, 0.3), 0.1, 0.55],
		[Vector3(0.02, 0, -0.12), Vector3(0.1, 1, -0.55), 0.09, 0.5],
		[Vector3(-0.06, 0, -0.06), Vector3(-0.3, 1, -0.4), 0.07, 0.38],
	]
	for s in specs:
		_crystal(st, s[0], (s[1] as Vector3).normalized(), s[2], s[3])
	st.generate_normals(true)
	return st.commit()


static func _crystal(st: SurfaceTool, root: Vector3, axis: Vector3, r: float, length: float) -> void:
	var side := axis.cross(Vector3(0.3, 0.1, 1.0)).normalized()
	var up := axis.cross(side).normalized()
	var ring_lo: Array[Vector3] = []
	var ring_hi: Array[Vector3] = []
	var start := root - axis * 0.15
	var shoulder := root + axis * length * 0.72
	for i in 6:
		var a := TAU * i / 6.0
		var o := (side * cos(a) + up * sin(a)) * r
		ring_lo.append(start + o)
		ring_hi.append(shoulder + o * 0.92)
	var tip := root + axis * length
	for i in 6:
		var j := (i + 1) % 6
		st.add_vertex(ring_lo[i]); st.add_vertex(ring_hi[j]); st.add_vertex(ring_hi[i])
		st.add_vertex(ring_lo[i]); st.add_vertex(ring_lo[j]); st.add_vertex(ring_hi[j])
		st.add_vertex(ring_hi[i]); st.add_vertex(ring_hi[j]); st.add_vertex(tip)
