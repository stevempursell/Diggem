class_name Quakes
extends Node
## Tidal quakes: every few minutes the black hole's pull shakes the ground and
## splits open a fissure somewhere near the player. It never touches the base,
## and it exposes deep bands (lumenite sits below 12 m) without digging down.

const FIRST_DELAY := 240.0
const MIN_GAP := 300.0
const MAX_GAP := 480.0
const SAFE_RADIUS := 9.0

var player: Player
var factory: Factory
var hazards: Hazards
var lander_pos := Vector3.ZERO
var time_left := FIRST_DELAY
var shaking := 0.0
var last_fissure := Vector3.INF
var _rng := RandomNumberGenerator.new()
var _marker: MeshInstance3D
var _marker_time := 0.0


func _ready() -> void:
	_rng.randomize()
	# A dust plume over the newest fissure so it can be found from a distance.
	_marker = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.2
	cm.bottom_radius = 1.6
	cm.height = 40.0
	cm.radial_segments = 8
	cm.rings = 1
	_marker.mesh = cm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.0, 0.7, 0.35, 0.35)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_marker.material_override = mat
	_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_marker.visible = false
	add_child(_marker)


func _process(delta: float) -> void:
	if player == null or player.frozen:
		return
	shaking = move_toward(shaking, 0.0, delta * 0.35)
	if _marker_time > 0.0:
		_marker_time -= delta
		_marker.visible = _marker_time > 0.0
		(_marker.material_override as StandardMaterial3D).albedo_color.a = 0.35 * clampf(_marker_time / 20.0, 0.0, 1.0)
	player.camera.h_offset = _rng.randf_range(-1, 1) * 0.06 * shaking
	player.camera.v_offset = _rng.randf_range(-1, 1) * 0.05 * shaking
	# Quakes arrive with tier 2, and come more often as Strain rises.
	if GameState.tier < 2:
		time_left = maxf(time_left, 120.0)
		return
	time_left -= delta
	if time_left <= 0.0:
		if hazards and hazards.is_storm():
			time_left = 30.0
			return
		var gap := lerpf(MAX_GAP * 1.25, MIN_GAP * 0.6, GameState.strain01())
		time_left = gap * _rng.randf_range(0.8, 1.2)
		quake()


## Shakes the ground and opens a fissure 30-60 m away. Returns where, or INF if
## no spot was found.
func quake() -> Vector3:
	shaking = 1.0
	Sfx.play("quake", -1.0, _rng.randf_range(0.85, 1.05))
	for i in 12:
		var ang := _rng.randf() * TAU
		var dist := _rng.randf_range(30.0, 60.0)
		var start := player.global_position + Vector3(cos(ang), 0, sin(ang)) * dist
		var ground = _ground(start)
		if ground == null:
			continue
		start.y = ground
		if _near_base(start, 18.0):
			continue
		_open(start, _rng.randf() * TAU)
		last_fissure = start
		_marker.position = start + Vector3(0, 20, 0)
		_marker_time = 120.0
		var compass := _compass(start - player.global_position)
		GameState.message.emit("Tidal quake. A fissure opened about %d m %s. Deep ore may be showing." % [roundi(dist), compass])
		return start
	GameState.message.emit("Tidal quake.")
	return Vector3.INF


func _open(start: Vector3, heading: float) -> void:
	var vt := factory.voxel_tool
	var dir := Vector3(cos(heading), 0, sin(heading))
	var side := Vector3(-dir.z, 0, dir.x)
	var length := _rng.randf_range(16.0, 26.0)
	var max_depth := _rng.randf_range(11.0, 17.0)
	var steps := int(length / 1.5)
	var wobble := _rng.randf() * TAU
	for i in steps + 1:
		var t := float(i) / steps
		var p := start + dir * (t - 0.5) * length + side * sin(t * 5.0 + wobble) * 1.6
		var g = _ground(p)
		if g == null:
			continue
		p.y = g
		if _near_base(p, SAFE_RADIUS):
			continue
		var depth := sin(t * PI) * max_depth + 1.0
		var width := 2.0 + sin(t * PI) * 2.2
		var d := 0.0
		while d < depth:
			var c := p - Vector3(0, d, 0)
			if vt.is_area_editable(AABB(c - Vector3.ONE * 3, Vector3.ONE * 6)):
				vt.mode = VoxelTool.MODE_REMOVE
				vt.do_sphere(c, width * (1.0 - 0.35 * d / depth))
			d += 1.4
		if i % 3 == 0:
			Effects.dig_burst(get_parent(), p, Vector3.UP, Color(0.55, 0.5, 0.45), false)


func _ground(p: Vector3) -> Variant:
	var space := factory.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, 110, p.z), Vector3(p.x, -110, p.z), 1)
	var hit := space.intersect_ray(q)
	return hit.position.y if hit else null


func _near_base(p: Vector3, r: float) -> bool:
	if Vector2(p.x - lander_pos.x, p.z - lander_pos.z).length() < r + 6.0:
		return true
	for m in factory.machines:
		var c := m.center()
		if Vector2(p.x - c.x, p.z - c.z).length() < r:
			return true
	return false


func _compass(v: Vector3) -> String:
	# -Z is north, +X is east.
	var a := fposmod(rad_to_deg(atan2(v.x, -v.z)), 360.0)
	var names := ["north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west"]
	return names[int(round(a / 45.0)) % 8]


func save_state() -> Dictionary:
	return {"time_left": time_left}


func load_state(d: Dictionary) -> void:
	time_left = d.get("time_left", FIRST_DELAY)
