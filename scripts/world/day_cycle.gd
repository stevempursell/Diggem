class_name DayCycle
extends Node
## Day and night. Moves the sun, sets the calm sky colours that the storm
## blends away from, and lights the night with the black hole's violet glow.
## Solar arrays read `solar()` for their output.

const DAY_SECONDS := 900.0

var sky: SkyRig
var hazards: Hazards
## 0..1 through the day. 0.2 is mid-morning, the time you land.
var t := 0.2
var _hole_light: DirectionalLight3D

const DAY := {
	"sky_top": Color(0.06, 0.15, 0.18), "sky_horizon": Color(0.52, 0.58, 0.55),
	"ground_horizon": Color(0.33, 0.3, 0.28), "fog": Color(0.58, 0.57, 0.52),
}
const DUSK := {
	"sky_top": Color(0.1, 0.12, 0.25), "sky_horizon": Color(0.85, 0.5, 0.35),
	"ground_horizon": Color(0.35, 0.28, 0.3), "fog": Color(0.6, 0.45, 0.4),
}
const NIGHT := {
	"sky_top": Color(0.02, 0.03, 0.07), "sky_horizon": Color(0.13, 0.1, 0.2),
	"ground_horizon": Color(0.08, 0.07, 0.1), "fog": Color(0.12, 0.1, 0.17),
}


func _ready() -> void:
	_hole_light = DirectionalLight3D.new()
	_hole_light.name = "HoleLight"
	_hole_light.light_color = Color(0.75, 0.55, 1.0)
	_hole_light.shadow_enabled = false
	sky.add_child(_hole_light)
	_hole_light.look_at_from_position(Vector3.ZERO, -SkyRig.HOLE_DIR, Vector3.UP)


## Sun height: above 0 is day.
func elevation() -> float:
	return sin(t * TAU) + 0.3


func is_night() -> bool:
	return elevation() < 0.0


## Share of full sunlight reaching a solar panel, 0..1.
func solar() -> float:
	var s := clampf(elevation() / 0.6, 0.0, 1.0)
	var storm := hazards.intensity if hazards else 0.0
	return s * (1.0 - 0.85 * storm)


func clock_text() -> String:
	var hours := fmod(t * 24.0 + 6.0, 24.0)
	return "%02d:%02d" % [int(hours), int(fmod(hours, 1.0) * 60.0)]


func _process(delta: float) -> void:
	t = fmod(t + delta / DAY_SECONDS, 1.0)
	var e := elevation()
	# The sun swings from east to west across the day half of the cycle.
	var pitch := -clampf(e, 0.05, 1.3) * 42.0
	var yaw := lerpf(110.0, -70.0, clampf(t / 0.6, 0.0, 1.0))
	sky.sun.rotation_degrees = Vector3(pitch, yaw, 0)
	var day_amt := smoothstep(-0.15, 0.35, e)
	var dusk_amt := 1.0 - absf(clampf(e / 0.35, -1.0, 1.0))
	var base := _mix(NIGHT, DAY, day_amt)
	base = _mix(base, DUSK, dusk_amt * 0.7)
	for k in base:
		sky.calm[k] = base[k]
	sky.calm["sun_energy"] = 2.1 * smoothstep(-0.05, 0.3, e)
	sky.calm["fog_density"] = lerpf(0.006, 0.0024, day_amt)
	sky.env.ambient_light_energy = lerpf(0.5, 0.8, day_amt)
	_hole_light.light_energy = lerpf(0.55, 0.0, day_amt)
	sky.sky_mat.set_night(1.0 - day_amt)
	sky.calm["sun_color"] = Color(1.0, 0.92, 0.82).lerp(Color(1.0, 0.6, 0.4), dusk_amt * 0.8)


func _mix(a: Dictionary, b: Dictionary, w: float) -> Dictionary:
	var out := {}
	for k in a:
		out[k] = (a[k] as Color).lerp(b[k], w)
	return out


func save_state() -> Dictionary:
	return {"t": t}


func load_state(d: Dictionary) -> void:
	t = d.get("t", 0.2)
