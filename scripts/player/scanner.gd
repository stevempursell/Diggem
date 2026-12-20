class_name Scanner
extends Node3D
## The survey scanner. A ping marks the ore hidden in the rock around the
## player with glowing points that show through the ground, then fade.
## It shows where ore is, not how the vein runs: that takes a test cut.
## Range grows with tier: 25 m, 50 m from tier 2, 100 m from tier 4.

const COOLDOWN := 4.0
const SHOW_SECONDS := 12.0
const MAX_POINTS := 6000
const SAMPLES_PER_FRAME := 2500

var player: Player
var vt: VoxelTool
var cooldown_left := 0.0

var _mm: MultiMeshInstance3D
var _mat: StandardMaterial3D
var _wave: MeshInstance3D
var _wave_mat: StandardMaterial3D
var _samples: PackedVector3Array = []
var _next := 0
var _count := 0
var _age := 99.0
var _range := 25.0


func _ready() -> void:
	top_level = true
	# Build this tier's sample pattern during loading rather than on the first ping.
	_offsets.call_deferred(scan_range())
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE * 0.38
	_mat = StandardMaterial3D.new()
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.vertex_color_use_as_albedo = true
	_mat.no_depth_test = true
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.disable_fog = true
	mesh.material = _mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = MAX_POINTS
	mm.visible_instance_count = 0
	_mm = MultiMeshInstance3D.new()
	_mm.multimesh = mm
	_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mm)

	_wave = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 24
	sm.rings = 12
	_wave.mesh = sm
	_wave_mat = StandardMaterial3D.new()
	_wave_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_wave_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_wave_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_wave_mat.albedo_color = Color(0.4, 0.95, 1.0, 0.0)
	_wave.material_override = _wave_mat
	_wave.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_wave.visible = false
	add_child(_wave)


func scan_range() -> float:
	if GameState.tier >= 4:
		return 100.0
	if GameState.tier >= 2:
		return 50.0
	return 25.0


## Starts a ping. Returns false while the scanner is recharging.
func ping() -> bool:
	if cooldown_left > 0.0:
		return false
	cooldown_left = COOLDOWN
	GameState.stat("scans")
	_range = scan_range()
	var origin := player.global_position + Vector3(0, 1.0, 0)
	global_position = Vector3.ZERO
	_wave.global_position = origin
	# Offsets inside the sphere, nearest first, so the reveal spreads outward.
	# Built once per range and reused, so a ping costs nothing up front.
	_samples = _offsets(_range)
	_origin = origin
	_next = 0
	_count = 0
	_age = 0.0
	_mm.multimesh.visible_instance_count = 0
	_wave.visible = true
	Sfx.play("scan", -6.0)
	return true


static var _offset_cache := {}
var _origin := Vector3.ZERO


static func _offsets(r: float) -> PackedVector3Array:
	if _offset_cache.has(r):
		return _offset_cache[r]
	var step := r / 14.0
	var n := 14
	var shells: Array = []
	shells.resize(n + 1)
	for i in shells.size():
		shells[i] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for x in range(-n, n + 1):
		for y in range(-n, n + 1):
			for z in range(-n, n + 1):
				var o := Vector3(x, y, z) * step
				var l := o.length()
				if l <= r:
					o += Vector3(rng.randf() - 0.5, rng.randf() - 0.5, rng.randf() - 0.5) * step * 0.6
					shells[mini(int(l / step), n)].append(o)
	var out := PackedVector3Array()
	for sh in shells:
		out.append_array(PackedVector3Array(sh))
	_offset_cache[r] = out
	return out


func _process(delta: float) -> void:
	cooldown_left = maxf(0.0, cooldown_left - delta)
	_age += delta
	# Pulse
	var wave_t := clampf(_age / 1.2, 0.0, 1.0)
	_wave.visible = wave_t < 1.0
	if _wave.visible:
		_wave.scale = Vector3.ONE * maxf(0.1, _range * wave_t)
		_wave_mat.albedo_color.a = 0.18 * (1.0 - wave_t)
	# Reveal a batch of samples each frame.
	var mm := _mm.multimesh
	var budget := SAMPLES_PER_FRAME
	while _next < _samples.size() and budget > 0 and _count < MAX_POINTS:
		var p := _origin + _samples[_next]
		_next += 1
		budget -= 1
		var id := Geology.material_at(p)
		if id == &"rock":
			continue
		if vt.get_voxel_f(p) >= 0.0:
			continue
		mm.set_instance_transform(_count, Transform3D(Basis.IDENTITY, p))
		mm.set_instance_color(_count, Db.item_color(id))
		_count += 1
		mm.visible_instance_count = _count
	# Fade out
	var fade := 1.0 - clampf((_age - SHOW_SECONDS * 0.6) / (SHOW_SECONDS * 0.4), 0.0, 1.0)
	_mat.albedo_color = Color(1.1, 1.1, 1.1, 0.9 * fade)
	_mm.visible = fade > 0.0 and _count > 0
