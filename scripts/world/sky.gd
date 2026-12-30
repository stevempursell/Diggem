class_name SkyRig
extends Node3D
## Sky, sun, fog, and the black hole with its containment stations.
## The black hole hangs at a fixed direction and follows the camera like a
## skybox, so it is always the same size on screen for a given GameState size.

const HOLE_DIR := Vector3(-0.35, 0.33, -0.84)
const HOLE_DISTANCE := 900.0
const HOLE_RADIUS := 72.0

var env: Environment
var sun: DirectionalLight3D
var sky_mat: PaintedSky
var hole_root: Node3D
var hole_scaled: Node3D
var stations_root: Node3D
var _station_count := -1

## Calm values, so the storm can blend away from them and back.
var calm := {
	"sky_top": Color(0.05, 0.22, 0.24),
	"sky_horizon": Color(0.45, 0.6, 0.55),
	"ground_horizon": Color(0.38, 0.4, 0.38),
	"fog": Color(0.55, 0.6, 0.56),
	"fog_density": 0.0032,
	"sun_energy": 1.25,
}


func _ready() -> void:
	_make_environment()
	_make_black_hole()


func _make_environment() -> void:
	sky_mat = PaintedSky.new()
	sky_mat.sky_top_color = calm.sky_top
	sky_mat.sky_horizon_color = calm.sky_horizon
	sky_mat.ground_bottom_color = Color(0.2, 0.2, 0.22)
	sky_mat.ground_horizon_color = calm.ground_horizon
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 1.6
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 6.0
	env.fog_enabled = true
	env.fog_light_color = calm.fog
	env.fog_density = calm.fog_density
	env.fog_sky_affect = 0.12
	# Distant rock takes on the sky's colour and a warm glow toward the sun,
	# so the canyon reads in layers. (Height fog was tried and dropped: it lit
	# the far canyon floor brighter than the skyline mesas, which then floated.)
	env.fog_aerial_perspective = 0.35
	env.fog_sun_scatter = 0.18
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_bloom = 0.05
	env.glow_hdr_threshold = 1.2
	env.ssao_enabled = true
	env.ssao_radius = 2.2
	env.ssao_intensity = 1.6
	env.ssao_power = 1.4
	# A touch more saturation and contrast for the painted, punchy look.
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.12
	env.adjustment_contrast = 1.06
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.12
	# Volumetric haze: thin, lit by the sun so shafts of light fall past the
	# canyon walls and through dust, tinted like the distance fog.
	env.volumetric_fog_density = VOL_FOG_DENSITY
	env.volumetric_fog_albedo = calm.fog
	env.volumetric_fog_anisotropy = 0.55
	env.volumetric_fog_length = 80.0
	env.volumetric_fog_detail_spread = 2.0
	env.volumetric_fog_ambient_inject = 0.25
	env.volumetric_fog_sky_affect = 0.0
	env.volumetric_fog_temporal_reprojection_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	# A soft blur on the far distance only (never near, so the hands and
	# what you're working on stay sharp).
	cam_attr = CameraAttributesPractical.new()
	cam_attr.dof_blur_far_distance = 90.0
	cam_attr.dof_blur_far_transition = 120.0
	cam_attr.dof_blur_amount = 0.05
	we.camera_attributes = cam_attr
	RenderingServer.camera_attributes_set_dof_blur_quality(RenderingServer.DOF_BLUR_QUALITY_LOW, true)
	add_child(we)
	_apply_video()
	Settings.changed.connect(_apply_video)

	sun = DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-42, 24, 0)
	sun.light_color = Color(1.0, 0.9, 0.78)
	sun.light_energy = calm.sun_energy
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.8
	sun.directional_shadow_max_distance = 110.0
	sun.directional_shadow_split_1 = 0.06
	sun.directional_shadow_split_2 = 0.18
	sun.directional_shadow_split_3 = 0.42
	sun.shadow_blur = 1.5
	sun.shadow_normal_bias = 1.2
	add_child(sun)


const VOL_FOG_DENSITY := 0.006
var cam_attr: CameraAttributesPractical


func _apply_video() -> void:
	env.volumetric_fog_enabled = Settings.volumetric_fog
	cam_attr.dof_blur_far_enabled = Settings.depth_of_field


func _unshaded(color: Color, emission := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	m.disable_fog = true
	if emission > 0.0:
		m.albedo_color = color * emission
	return m


func _make_black_hole() -> void:
	hole_root = Node3D.new()
	hole_root.name = "BlackHole"
	add_child(hole_root)
	hole_scaled = Node3D.new()
	hole_root.add_child(hole_scaled)

	# One card does the whole hole: shadow, lensed disc, photon ring and glow.
	# hole_root faces the player, so a plain quad always faces the camera.
	var card := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2.ONE * HOLE_RADIUS * 12.0
	card.mesh = q
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/black_hole.gdshader")
	m.set_shader_parameter("extent", 6.0)
	card.material_override = m
	card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hole_scaled.add_child(card)

	stations_root = Node3D.new()
	stations_root.rotation_degrees = Vector3(78, 0, 12)
	hole_root.add_child(stations_root)


## One containment station per tier reached, plus three to start with,
## linked by beams. They are how progress shows up in the sky.
func _rebuild_stations(count: int) -> void:
	for c in stations_root.get_children():
		c.queue_free()
	var radius := HOLE_RADIUS * 2.6
	var ring_mat := StandardMaterial3D.new()
	ring_mat.albedo_color = Color(0.2, 0.2, 0.25)
	ring_mat.disable_fog = true
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var beam_mat := _unshaded(Color(0.65, 0.45, 1.0), 2.2)
	var points: Array[Vector3] = []
	for i in count:
		var a := TAU * i / count
		var p := Vector3(cos(a), 0, sin(a)) * radius
		points.append(p)
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = HOLE_RADIUS * 0.42
		tm.outer_radius = HOLE_RADIUS * 0.6
		tm.rings = 10
		tm.ring_segments = 6
		ring.mesh = tm
		ring.material_override = ring_mat
		var axis := (-p.normalized() + Vector3.UP * 0.8).normalized()
		ring.transform = Transform3D(Basis(Quaternion(Vector3.UP, axis)), p)
		stations_root.add_child(ring)
		var hub := MeshInstance3D.new()
		var hs := SphereMesh.new()
		hs.radius = HOLE_RADIUS * 0.16
		hs.height = HOLE_RADIUS * 0.32
		hs.radial_segments = 8
		hs.rings = 4
		hub.mesh = hs
		hub.material_override = beam_mat
		hub.position = p
		stations_root.add_child(hub)
	for i in count:
		_beam(points[i], points[(i + 1) % count], beam_mat)


func _beam(a: Vector3, b: Vector3, m: Material) -> void:
	var beam := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.6
	cm.bottom_radius = 1.6
	cm.height = a.distance_to(b)
	cm.radial_segments = 5
	cm.rings = 1
	beam.mesh = cm
	beam.material_override = m
	stations_root.add_child(beam)
	beam.transform = Transform3D(Basis(Quaternion(Vector3.UP, (b - a).normalized())), (a + b) * 0.5)


## Far mesas past the edge of the loaded terrain, so the world ends in a
## skyline instead of a flat cut. Two rings: a darker near one and a paler far
## one that the fog pushes back. They follow the camera, so they never get closer.
var skyline: Node3D
var _skyline_mats: Array[StandardMaterial3D] = []
var _skyline_rock: Array[Color] = []
var _skyline_haze: Array[float] = []
var _skyline_radius: Array[float] = []


func _build_skyline() -> void:
	skyline = Node3D.new()
	skyline.name = "Skyline"
	add_child(skyline)
	_skyline_ring(470.0, 260, 11, Color(0.34, 0.31, 0.35), 18.0, 62.0, 0.35)
	_skyline_ring(640.0, 300, 29, Color(0.36, 0.36, 0.42), 35.0, 105.0, 0.55)


func _skyline_ring(radius: float, segments: int, seed_value: int, color: Color, lo: float, hi: float, haze: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	# Mesa profile: runs of flat tops at random heights, with short steep steps between.
	var heights := PackedFloat32Array()
	var h := rng.randf_range(lo, hi)
	var run := 0
	for i in segments:
		if run <= 0:
			run = rng.randi_range(3, 12)
			h = rng.randf_range(lo, hi) if rng.randf() < 0.75 else lo * 0.4
		heights.append(h + rng.randf_range(-1.5, 1.5))
		run -= 1
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in segments:
		var a0 := TAU * i / segments
		var a1 := TAU * (i + 1) / segments
		var p0 := Vector3(cos(a0), 0, sin(a0)) * radius
		var p1 := Vector3(cos(a1), 0, sin(a1)) * radius
		var t0 := p0 + Vector3(0, heights[i], 0)
		var t1 := p1 + Vector3(0, heights[(i + 1) % segments], 0)
		var b0 := p0 + Vector3(0, -60, 0)
		var b1 := p1 + Vector3(0, -60, 0)
		var shade := Color.WHITE * rng.randf_range(0.9, 1.08)
		shade.a = 1.0
		st.set_color(shade)
		for v in [b0, t0, t1, b0, t1, b1]:
			st.add_vertex(v)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.disable_fog = true
	mi.material_override = m
	_skyline_mats.append(m)
	_skyline_rock.append(color)
	_skyline_haze.append(haze)
	_skyline_radius.append(radius)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 2000.0
	skyline.add_child(mi)


func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if skyline == null:
		_build_skyline()
	if cam:
		skyline.global_position = Vector3(cam.global_position.x, 0.0, cam.global_position.z)
	# Lit like the land, hazed toward the current fog, so it sits behind the terrain at any hour.
	var light := clampf(sun.light_energy / 1.5, 0.0, 1.0) * 0.7 + 0.3
	# The mesas are never less hazed than the real canyon in front of them
	# would be at their distance, or they float dark above a pale fog bank.
	for i in _skyline_mats.size():
		var fogged := 1.0 - exp(-_skyline_radius[i] * env.fog_density)
		var haze := maxf(_skyline_haze[i], fogged * 0.93)
		_skyline_mats[i].albedo_color = (_skyline_rock[i] * light).lerp(env.fog_light_color, haze)
	if cam:
		hole_root.global_position = cam.global_position + HOLE_DIR.normalized() * HOLE_DISTANCE
	hole_root.look_at(hole_root.global_position + HOLE_DIR, Vector3.UP)
	hole_scaled.scale = Vector3.ONE * GameState.black_hole_size
	var want := mini(3 + GameState.tier, 10)
	if want != _station_count:
		_station_count = want
		_rebuild_stations(want)
	stations_root.rotate_object_local(Vector3.UP, _delta * 0.01)
