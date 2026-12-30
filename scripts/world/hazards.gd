class_name Hazards
extends Node3D
## Ion storms: the planet's environmental pressure.
## A storm is announced, then rolls in: the sky turns violet, fog closes in,
## lightning flashes, and anyone standing out in the open drains suit power
## fast. Rock overhead is shelter, so digging in is the natural answer.

signal phase_changed(phase: int)

enum Phase { CALM, WARNING, STORM }

const CALM_SECONDS := 170.0
const WARNING_SECONDS := 25.0
const STORM_SECONDS := 55.0

var sky: SkyRig
var phase := Phase.CALM
var time_left := CALM_SECONDS
## 0 calm, 1 full storm. Visuals and drain follow this, so changes are smooth.
var intensity := 0.0
var _flash := 0.0
var _flash_timer := 2.0
var _bolt: MeshInstance3D
var _bolt_mat: StandardMaterial3D
## The storm's funnel, out on the horizon. It shows as a storm approaches.
var _funnel: MeshInstance3D
var _funnel_mat: ShaderMaterial
const FUNNEL_DIR := Vector3(-0.9, 0.0, -0.32)
const FUNNEL_DISTANCE := 420.0
var _wind: CPUParticles3D

var storm := {
	"sky_top": Color(0.1, 0.04, 0.16),
	"sky_horizon": Color(0.32, 0.22, 0.42),
	"ground_horizon": Color(0.2, 0.17, 0.25),
	"fog": Color(0.36, 0.28, 0.46),
	"fog_density": 0.022,
	"sun_energy": 0.35,
}


var _wind_snd: AudioStreamPlayer
## A light breeze in calm weather, fading as a storm's roar comes in.
var _breeze: AudioStreamPlayer


func _ready() -> void:
	_wind_snd = AudioStreamPlayer.new()
	_wind_snd.stream = Sfx.streams.get("storm_loop", Sfx.streams.get("wind_loop"))
	_wind_snd.bus = "SFX"
	add_child(_wind_snd)
	_breeze = AudioStreamPlayer.new()
	_breeze.stream = Sfx.streams.get("wind_loop")
	_breeze.bus = "SFX"
	_breeze.volume_db = -24.0
	add_child(_breeze)
	if DisplayServer.get_name() != "headless":
		_breeze.play()
	_bolt_mat = StandardMaterial3D.new()
	_bolt_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_bolt_mat.albedo_color = Color(2.2, 1.8, 3.2)
	_bolt_mat.disable_fog = true
	_bolt = MeshInstance3D.new()
	_bolt.material_override = _bolt_mat
	_bolt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bolt.visible = false
	add_child(_bolt)
	_make_funnel()

	_wind = CPUParticles3D.new()
	_wind.amount = 300
	_wind.lifetime = 1.2
	_wind.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_wind.emission_box_extents = Vector3(25, 8, 25)
	_wind.direction = Vector3(1, -0.15, 0.3)
	_wind.spread = 8.0
	_wind.gravity = Vector3.ZERO
	_wind.initial_velocity_min = 22.0
	_wind.initial_velocity_max = 30.0
	_wind.local_coords = false
	var streak := BoxMesh.new()
	streak.size = Vector3(1.4, 0.03, 0.03)
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.albedo_color = Color(0.75, 0.65, 0.9, 0.5)
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	streak.material = sm
	_wind.mesh = streak
	_wind.particle_flag_align_y = false
	_wind.emitting = false
	add_child(_wind)


func is_storm() -> bool:
	return phase == Phase.STORM


## Skips straight to the next phase (debug key and screenshots).
func advance() -> void:
	time_left = 0.0


## Storms start once the player is launching (tier 1). Strain sets how long the calm lasts.
func active() -> bool:
	return GameState.tier >= 1


func calm_seconds() -> float:
	return lerpf(420.0, 150.0, GameState.strain01())


func _process(delta: float) -> void:
	if phase == Phase.CALM and not active():
		time_left = maxf(time_left, 90.0)
	time_left -= delta
	if time_left <= 0.0:
		match phase:
			Phase.CALM:
				phase = Phase.WARNING
				time_left = WARNING_SECONDS
				GameState.message.emit("Ion storm approaching. Get under rock or back to the lander.")
			Phase.WARNING:
				phase = Phase.STORM
				time_left = STORM_SECONDS
				GameState.message.emit("Ion storm. Suit power drains fast in the open.")
			Phase.STORM:
				phase = Phase.CALM
				time_left = calm_seconds()
				GameState.message.emit("The storm has passed.")
		phase_changed.emit(phase)
	var target := 1.0 if phase == Phase.STORM else (0.15 if phase == Phase.WARNING else 0.0)
	intensity = move_toward(intensity, target, delta / 6.0)
	_apply_look(delta)


func _apply_look(delta: float) -> void:
	if sky == null:
		return
	var t := intensity
	sky.sky_mat.sky_top_color = (sky.calm.sky_top as Color).lerp(storm.sky_top, t)
	sky.sky_mat.sky_horizon_color = (sky.calm.sky_horizon as Color).lerp(storm.sky_horizon, t)
	sky.sky_mat.ground_horizon_color = (sky.calm.ground_horizon as Color).lerp(storm.ground_horizon, t)
	sky.sky_mat.set_storm(t)
	sky.env.fog_light_color = (sky.calm.fog as Color).lerp(storm.fog, t)
	sky.env.fog_density = lerpf(sky.calm.fog_density, storm.fog_density, t)
	sky.env.volumetric_fog_albedo = sky.env.fog_light_color
	sky.env.volumetric_fog_density = sky.VOL_FOG_DENSITY * lerpf(1.0, 3.0, t)

	# Lightning
	_flash = move_toward(_flash, 0.0, delta * 6.0)
	if t > 0.6:
		_flash_timer -= delta
		if _flash_timer <= 0.0:
			_flash_timer = randf_range(1.5, 5.0)
			_flash = 1.0
			_strike()
	_bolt.visible = _flash > 0.5
	sky.sun.light_energy = lerpf(sky.calm.sun_energy, storm.sun_energy, t) + _flash * 2.5
	sky.sun.light_color = (sky.calm.get("sun_color", Color(1.0, 0.9, 0.78)) as Color).lerp(Color(0.8, 0.7, 1.0), maxf(t * 0.6, _flash))

	_wind_snd.volume_db = linear_to_db(maxf(t, 0.001)) - 4.0
	if t > 0.02 and not _wind_snd.playing:
		_wind_snd.play()
	elif t <= 0.02 and _wind_snd.playing:
		_wind_snd.stop()
	_breeze.volume_db = lerpf(-24.0, -44.0, clampf(t * 2.0, 0.0, 1.0))

	var cam := get_viewport().get_camera_3d()
	_funnel.visible = t > 0.01
	_funnel_mat.set_shader_parameter("amount", smoothstep(0.0, 0.6, t))
	if cam:
		_funnel.global_position = Vector3(cam.global_position.x, 0, cam.global_position.z) \
			+ FUNNEL_DIR.normalized() * FUNNEL_DISTANCE + Vector3(0, 130, 0)
	_wind.emitting = t > 0.5
	if cam:
		_wind.global_position = cam.global_position + Vector3(-12, 2, -4)


func _make_funnel() -> void:
	var cm := CylinderMesh.new()
	cm.top_radius = 75.0
	cm.bottom_radius = 7.0
	cm.height = 300.0
	cm.radial_segments = 32
	cm.rings = 24
	cm.cap_top = false
	cm.cap_bottom = false
	_funnel_mat = ShaderMaterial.new()
	_funnel_mat.shader = load("res://shaders/storm_funnel.gdshader")
	_funnel = MeshInstance3D.new()
	_funnel.mesh = cm
	_funnel.material_override = _funnel_mat
	_funnel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_funnel.visible = false
	add_child(_funnel)


## A jagged bolt somewhere out on the horizon.
func _strike() -> void:
	Sfx.play("thunder", randf_range(-9.0, -3.0), randf_range(0.8, 1.15))
	# The bolt's own crack, before the rumble rolls in.
	Sfx.play("arc", randf_range(-14.0, -8.0), randf_range(0.7, 1.0))
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	# Most bolts fall around the funnel; some anywhere on the horizon.
	var a := atan2(FUNNEL_DIR.z, FUNNEL_DIR.x) + randf_range(-0.5, 0.5) if randf() < 0.6 else randf() * TAU
	var base := cam.global_position + Vector3(cos(a), 0, sin(a)) * randf_range(60, 140)
	base.y = cam.global_position.y - 10.0
	var im := ImmediateMesh.new()
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var p := base + Vector3(0, 90, 0)
	var w := 1.2
	while p.y > base.y:
		var q := p + Vector3(randf_range(-6, 6), -randf_range(6, 12), randf_range(-6, 6))
		var side := (q - p).cross(cam.global_position - p).normalized() * w
		im.surface_add_vertex(p - side); im.surface_add_vertex(p + side); im.surface_add_vertex(q + side)
		im.surface_add_vertex(p - side); im.surface_add_vertex(q + side); im.surface_add_vertex(q - side)
		p = q
	im.surface_end()
	_bolt.mesh = im


func save_state() -> Dictionary:
	return {"phase": phase, "time_left": time_left}


func load_state(d: Dictionary) -> void:
	phase = int(d.get("phase", Phase.CALM)) as Phase
	time_left = d.get("time_left", CALM_SECONDS)
	intensity = 1.0 if phase == Phase.STORM else 0.0
