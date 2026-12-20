class_name Effects
extends RefCounted
## Short-lived particle bursts: sparks and rock chips where something cuts rock.

static var _chip_mesh: Mesh
static var _spark_mesh: Mesh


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
	if sparks:
		var s := _make(parent, pos, normal, _spark_mesh, 14, 0.25)
		s.color = Color(3.0, 1.5, 0.4)
		s.initial_velocity_min = 5.0
		s.initial_velocity_max = 10.0
		s.gravity = Vector3(0, -6, 0)
		s.particle_flag_align_y = true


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
