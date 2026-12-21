class_name Dust
extends Node3D
## Wind-blown dust that drifts low across the ground around the player, so
## the air has depth. Thin on a calm day, thick and fast in a storm.

var target: Node3D
var hazards: Hazards
var sky: SkyRig

var _p: CPUParticles3D
var _mat: StandardMaterial3D


func _ready() -> void:
	top_level = true
	var q := QuadMesh.new()
	q.size = Vector2(5.0, 2.2)
	_mat = StandardMaterial3D.new()
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.vertex_color_use_as_albedo = true
	_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	_mat.albedo_texture = _wisp_texture()
	_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_mat.proximity_fade_enabled = true
	_mat.proximity_fade_distance = 1.2
	_mat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	_mat.distance_fade_min_distance = 2.0
	_mat.distance_fade_max_distance = 7.0
	q.material = _mat
	_p = CPUParticles3D.new()
	_p.mesh = q
	_p.amount = 70
	_p.lifetime = 9.0
	_p.preprocess = 9.0
	_p.local_coords = false
	_p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_p.emission_box_extents = Vector3(38, 1.2, 38)
	_p.direction = Vector3(1, 0.04, 0.3)
	_p.spread = 10.0
	_p.gravity = Vector3.ZERO
	_p.initial_velocity_min = 1.6
	_p.initial_velocity_max = 3.2
	_p.scale_amount_min = 0.6
	_p.scale_amount_max = 1.8
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0.0))
	ramp.add_point(0.25, Color(1, 1, 1, 1.0))
	ramp.add_point(0.75, Color(1, 1, 1, 1.0))
	ramp.set_color(ramp.get_point_count() - 1, Color(1, 1, 1, 0.0))
	_p.color_ramp = ramp
	_p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_p)


func _process(_delta: float) -> void:
	if target == null:
		return
	_p.global_position = target.global_position + Vector3(0, 1.0, 0)
	var storm := hazards.intensity if hazards else 0.0
	_p.speed_scale = 1.0 + storm * 3.0
	# Take the fog's colour, a little lighter, so dust sits in the scene at any hour.
	var c: Color = sky.env.fog_light_color.lerp(Color(0.8, 0.68, 0.55), 0.45) if sky else Color(0.7, 0.6, 0.5)
	c.a = lerpf(0.17, 0.36, storm)
	_p.color = c


## A long soft streak, thicker in the middle, with ragged ends.
static func _wisp_texture() -> Texture2D:
	var w := 128
	var h := 48
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var n := FastNoiseLite.new()
	n.seed = 5
	n.frequency = 0.035
	for y in h:
		for x in w:
			var u := (x + 0.5) / w * 2.0 - 1.0
			var v := (y + 0.5) / h * 2.0 - 1.0
			var a := clampf(1.0 - u * u, 0.0, 1.0) * clampf(1.0 - v * v, 0.0, 1.0)
			a *= clampf(0.55 + n.get_noise_2d(x, y * 2.5) * 0.9, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a * a))
	return ImageTexture.create_from_image(img)
