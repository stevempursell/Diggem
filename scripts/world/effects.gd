class_name Effects
extends RefCounted
## Short-lived particle bursts: sparks and rock chips where something cuts rock.

static var _chip_mesh: Mesh
static var _spark_mesh: Mesh
static var _dust_mesh: Mesh
static var _dust_ramp: Gradient
static var _dust_curve: Curve


static func _meshes() -> void:
	if _chip_mesh:
		return
	var chip := PrismMesh.new()
	chip.size = Vector3(0.16, 0.12, 0.12)
	var cm := StandardMaterial3D.new()
	cm.vertex_color_use_as_albedo = true
	cm.roughness = 1.0
	chip.material = cm
	_chip_mesh = chip
	var spark := BoxMesh.new()
	spark.size = Vector3(0.03, 0.03, 0.22)
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.vertex_color_use_as_albedo = true
	spark.material = sm
	_spark_mesh = spark
	# Dust: soft round billboards that swell and fade, drawn in a few flat steps.
	var dust := QuadMesh.new()
	dust.size = Vector2(0.9, 0.9)
	var dm := StandardMaterial3D.new()
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.vertex_color_use_as_albedo = true
	dm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	dm.albedo_texture = _puff_texture()
	dm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	dm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	dust.material = dm
	_dust_mesh = dust
	_dust_ramp = Gradient.new()
	_dust_ramp.set_color(0, Color(1, 1, 1, 0.75))
	_dust_ramp.set_color(1, Color(1, 1, 1, 0.0))
	_dust_curve = Curve.new()
	_dust_curve.add_point(Vector2(0, 0.4))
	_dust_curve.add_point(Vector2(0.4, 1.0))
	_dust_curve.add_point(Vector2(1, 1.3))


## A round puff with a hard-ish edge and two flat inner tones, not a soft blur.
static func _puff_texture() -> Texture2D:
	var size := 64
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			var d := Vector2(x - size / 2.0 + 0.5, y - size / 2.0 + 0.5).length() / (size / 2.0)
			var a := 0.0
			if d < 0.55:
				a = 1.0
			elif d < 0.95:
				a = 0.7
			var shade := 1.0 if (x + y * 0.6) < size * 1.0 else 0.85
			img.set_pixel(x, y, Color(shade, shade, shade, a))
	return ImageTexture.create_from_image(img)


static func dig_burst(parent: Node, pos: Vector3, normal: Vector3, rock_color: Color, sparks := true) -> void:
	_meshes()
	var chips := _make(parent, pos, normal, _chip_mesh, 10, 0.7)
	chips.color = rock_color
	chips.initial_velocity_min = 2.0
	chips.initial_velocity_max = 5.0
	chips.gravity = Vector3(0, -12, 0)
	chips.angular_velocity_min = -400
	chips.angular_velocity_max = 400
	chips.scale_amount_min = 0.6
	chips.scale_amount_max = 1.6
	var dust := _make(parent, pos + normal * 0.2, normal, _dust_mesh, 6, 1.1)
	dust.color = rock_color.lerp(Color(0.62, 0.58, 0.56), 0.5)
	dust.color_ramp = _dust_ramp
	dust.scale_amount_curve = _dust_curve
	dust.scale_amount_min = 0.7
	dust.scale_amount_max = 1.4
	dust.initial_velocity_min = 0.6
	dust.initial_velocity_max = 1.8
	dust.damping_min = 1.5
	dust.damping_max = 2.5
	dust.gravity = Vector3(0, 0.4, 0)
	dust.spread = 70.0
	if sparks:
		var s := _make(parent, pos, normal, _spark_mesh, 14, 0.25)
		s.color = Color(3.0, 1.5, 0.4)
		s.initial_velocity_min = 5.0
		s.initial_velocity_max = 10.0
		s.gravity = Vector3(0, -6, 0)
		s.particle_flag_align_y = true


## A few sparks and grit while the drill grinds between bites.
static func grind(parent: Node, pos: Vector3, normal: Vector3) -> void:
	_meshes()
	var s := _make(parent, pos, normal, _spark_mesh, 5, 0.2)
	s.color = Color(3.0, 1.5, 0.4)
	s.initial_velocity_min = 4.0
	s.initial_velocity_max = 8.0
	s.gravity = Vector3(0, -6, 0)
	s.particle_flag_align_y = true
	var g := _make(parent, pos, normal, _chip_mesh, 3, 0.4)
	g.color = Color(0.55, 0.5, 0.48)
	g.scale_amount_min = 0.3
	g.scale_amount_max = 0.6
	g.initial_velocity_min = 1.5
	g.initial_velocity_max = 3.0
	g.gravity = Vector3(0, -12, 0)


static func _make(parent: Node, pos: Vector3, normal: Vector3, mesh: Mesh, amount: int, life: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.mesh = mesh
	p.amount = amount
	p.lifetime = life
	p.one_shot = true
	p.explosiveness = 0.95
	p.direction = normal if normal.length() > 0.1 else Vector3.UP
	p.spread = 55.0
	p.local_coords = false
	parent.add_child(p)
	p.global_position = pos
	p.emitting = true
	p.finished.connect(p.queue_free)
	return p
