class_name PaintedSky
extends ShaderMaterial
## The painted sky shader with the same colour properties as
## ProceduralSkyMaterial, so the day cycle and storms can drive either.

var sky_top_color: Color:
	set(v):
		sky_top_color = v
		set_shader_parameter("sky_top_color", v)
var sky_horizon_color: Color:
	set(v):
		sky_horizon_color = v
		set_shader_parameter("sky_horizon_color", v)
var ground_horizon_color: Color:
	set(v):
		ground_horizon_color = v
		set_shader_parameter("ground_horizon_color", v)
var ground_bottom_color: Color:
	set(v):
		ground_bottom_color = v
		set_shader_parameter("ground_bottom_color", v)


func _init() -> void:
	shader = load("res://shaders/painted_sky.gdshader")
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.012
	noise.fractal_octaves = 4
	var tex := NoiseTexture2D.new()
	tex.width = 512
	tex.height = 512
	tex.seamless = true
	tex.noise = noise
	set_shader_parameter("cloud_noise", tex)


func set_storm(t: float) -> void:
	set_shader_parameter("storm", t)


func set_night(t: float) -> void:
	set_shader_parameter("night", t)
