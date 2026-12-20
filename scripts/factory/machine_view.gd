class_name MachineView
extends Node3D
## Draws one Machine: its model, spinning parts, items on belts, the rocket.
## Reads the simulation and never changes it.

var machine: Machine
var _spinners: Array[Node3D] = []
var _item_mesh: MeshInstance3D
var _item_mats: Dictionary = {}
var _rocket: Node3D
var _flame: CPUParticles3D
var _body: StaticBody3D
var _last_bite_seen: Array = []
var _spin_speed := 0.0
var _hum: AudioStreamPlayer3D
var _last_pad_state := -1
var _filter_lamp: MeshInstance3D
var _held_mesh: MeshInstance3D


func _ready() -> void:
	position = machine.center()
	rotation.y = -machine.dir * PI / 2.0
	var model: Node3D = machine.def.model.instantiate()
	add_child(model)
	_find_spinners(model)

	_body = StaticBody3D.new()
	_body.collision_layer = Factory.MACHINE_LAYER
	_body.collision_mask = 0
	_body.set_meta("machine", machine)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	var fp := Vector2(machine.def.footprint) * Factory.CELL * 0.92
	box.size = Vector3(fp.x, machine.def.collision_height, fp.y)
	shape.shape = box
	shape.position.y = machine.def.collision_height * 0.5
	_body.add_child(shape)
	add_child(_body)
	if machine is DrillRig:
		# Keep the rock around a rig loaded, with collisions for its spoil heap,
		# so it keeps working when the player is out of draw distance.
		var keep := VoxelViewer.new()
		keep.view_distance = 32
		keep.requires_visuals = false
		keep.requires_collisions = true
		add_child(keep)

	if not machine is Conveyor and not machine is LaunchPad and not machine is Hopper and not machine is Splitter:
		var snd := "smelter_loop" if machine is Smelter else ("drill_loop" if machine is DrillRig else "machine_loop")
		_hum = Sfx.loop_player(snd, self, -16.0 if machine is DrillRig else -12.0)
		if machine is DrillRig:
			_hum.pitch_scale = 0.55
		_hum.position.y = 1.0

	if machine is Splitter:
		_held_mesh = MeshInstance3D.new()
		var hm := PrismMesh.new()
		hm.size = Vector3(0.36, 0.28, 0.32)
		_held_mesh.mesh = hm
		_held_mesh.position.y = 0.62
		_held_mesh.visible = false
		add_child(_held_mesh)
	if machine is Sorter:
		_filter_lamp = MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.16
		sm.height = 0.32
		sm.radial_segments = 8
		sm.rings = 4
		_filter_lamp.mesh = sm
		_filter_lamp.position = Vector3(0, 1.78, 0.3)
		add_child(_filter_lamp)

	if machine is Conveyor:
		_item_mesh = MeshInstance3D.new()
		var pm := PrismMesh.new()
		pm.size = Vector3(0.42, 0.32, 0.38)
		_item_mesh.mesh = pm
		_item_mesh.top_level = true
		_item_mesh.visible = false
		add_child(_item_mesh)
	if machine is LaunchPad:
		_rocket = (load("res://assets/models/rocket.glb") as PackedScene).instantiate()
		_rocket.position = Vector3(0, 0.38, 0)
		add_child(_rocket)
		_flame = CPUParticles3D.new()
		_flame.amount = 60
		_flame.lifetime = 0.8
		_flame.direction = Vector3.DOWN
		_flame.spread = 14.0
		_flame.initial_velocity_min = 10.0
		_flame.initial_velocity_max = 16.0
		_flame.gravity = Vector3.ZERO
		_flame.scale_amount_min = 0.6
		_flame.scale_amount_max = 1.8
		var fm := SphereMesh.new()
		fm.radius = 0.3
		fm.height = 0.6
		fm.radial_segments = 6
		fm.rings = 3
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.vertex_color_use_as_albedo = true
		fm.material = mat
		_flame.mesh = fm
		var grad := Gradient.new()
		grad.set_color(0, Color(4.0, 2.6, 1.2))
		grad.set_color(1, Color(0.5, 0.45, 0.45))
		_flame.color_ramp = grad
		_flame.local_coords = false
		_flame.emitting = false
		_rocket.add_child(_flame)


func _find_spinners(n: Node) -> void:
	if n is Node3D and String(n.name).begins_with("Spin"):
		_spinners.append(n)
	for c in n.get_children():
		_find_spinners(c)


func _item_material(id: StringName) -> Material:
	if not _item_mats.has(id):
		var m := StandardMaterial3D.new()
		m.albedo_color = Db.item_color(id)
		m.roughness = 0.8
		_item_mats[id] = m
	return _item_mats[id]


const BUILD_SECONDS := 1.0
static var _build_shader: Shader
## 0..1 while building in (rising), or taking down (falling); -1 when idle.
var _build_t := -1.0
var _build_dir := 1.0
var _build_mats: Array[ShaderMaterial] = []
var _build_meshes: Array[MeshInstance3D] = []
var _build_spark := 0.0


## Plays the build-in: the machine fills in from the ground up behind a glowing line.
func play_build() -> void:
	_start_build(1.0)
	_build_t = 0.0


## Plays the build-in backwards, then frees this view. The collision goes at once.
func play_dismantle() -> void:
	if _body:
		_body.queue_free()
		_body = null
	_start_build(-1.0)
	_build_t = 1.0


func _start_build(dir: float) -> void:
	_build_dir = dir
	if _build_shader == null:
		_build_shader = load("res://shaders/build_in.gdshader")
	_build_meshes.clear()
	_build_mats.clear()
	_collect_meshes(self)
	for mi in _build_meshes:
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var src := mi.get_active_material(i)
			var bm := ShaderMaterial.new()
			bm.shader = _build_shader
			if src is BaseMaterial3D:
				bm.set_shader_parameter("albedo", src.albedo_color)
				if src.albedo_texture:
					bm.set_shader_parameter("albedo_tex", src.albedo_texture)
				bm.set_shader_parameter("roughness", src.roughness)
				bm.set_shader_parameter("metallic", src.metallic)
			mi.set_surface_override_material(i, bm)
			_build_mats.append(bm)
	_set_cut(0.0 if dir > 0.0 else 1.0)


func _collect_meshes(n: Node) -> void:
	if n is MeshInstance3D and n != _item_mesh:
		_build_meshes.append(n)
	for c in n.get_children():
		_collect_meshes(c)


func _set_cut(t: float) -> void:
	var y := global_position.y - 0.1 + (machine.def.collision_height + 0.6) * t
	for bm in _build_mats:
		bm.set_shader_parameter("cut_y", y)


func _update_build(delta: float) -> void:
	_build_t += _build_dir * delta / BUILD_SECONDS
	var t := clampf(_build_t, 0.0, 1.0)
	# Ease so the line slows as it reaches the top.
	_set_cut(1.0 - pow(1.0 - t, 2.0))
	_build_spark -= delta
	if _build_spark <= 0.0:
		_build_spark = 0.08
		var fp := Vector2(machine.def.footprint) * Factory.CELL * 0.45
		var y := global_position.y + (machine.def.collision_height + 0.6) * (1.0 - pow(1.0 - t, 2.0))
		var at := global_position + Vector3(randf_range(-fp.x, fp.x), 0, randf_range(-fp.y, fp.y))
		at.y = y
		Effects.grind(get_parent(), at, Vector3.UP)
	if _build_dir > 0.0 and _build_t >= 1.0:
		_build_t = -1.0
		for mi in _build_meshes:
			if is_instance_valid(mi) and mi.mesh:
				for i in mi.mesh.get_surface_count():
					mi.set_surface_override_material(i, null)
		_build_mats.clear()
		_build_meshes.clear()
	elif _build_dir < 0.0 and _build_t <= 0.0:
		queue_free()


func _process(delta: float) -> void:
	if _build_t >= 0.0:
		_update_build(delta)
	if _hum:
		if machine.spinning and not _hum.playing:
			_hum.play(randf() * 0.5)
		elif not machine.spinning and _hum.playing:
			_hum.stop()
	_spin_speed = move_toward(_spin_speed, 14.0 if machine.spinning else 0.0, delta * 20.0)
	for s in _spinners:
		s.rotate_object_local(Vector3.UP if String(s.name).begins_with("SpinUp") else Vector3.FORWARD, _spin_speed * delta)

	if _item_mesh:
		var c := machine as Conveyor
		_item_mesh.visible = c.item != &""
		if _item_mesh.visible:
			_item_mesh.global_position = c.item_position()
			_item_mesh.material_override = _item_material(c.item)

	if _held_mesh:
		var sp := machine as Splitter
		_held_mesh.visible = sp.item != &""
		if _held_mesh.visible:
			_held_mesh.material_override = _item_material(sp.item)
	if _filter_lamp:
		var so := machine as Sorter
		var m := _item_material(so.filter) as StandardMaterial3D
		if not m.emission_enabled:
			m.emission_enabled = true
			m.emission = m.albedo_color
			m.emission_energy_multiplier = 1.5
		_filter_lamp.material_override = m

	if machine is DrillRig:
		var d := machine as DrillRig
		if not d.last_bite.is_empty() and d.last_bite != _last_bite_seen:
			_last_bite_seen = d.last_bite
			Effects.dig_burst(get_parent(), d.last_bite[0], d.last_bite[1], d.last_bite[2])
			d.last_bite = []

	if _rocket:
		var pad := machine as LaunchPad
		if pad.state != _last_pad_state:
			if pad.state == LaunchPad.State.LAUNCHING and _last_pad_state != -1:
				Sfx.play("launch", -2.0)
			_last_pad_state = pad.state
		var h := pad.rocket_height()
		_rocket.position.y = 0.38 + h * h * 400.0 + h * 30.0
		var shake := 0.04 if pad.state == LaunchPad.State.LAUNCHING else 0.0
		_rocket.position.x = randf_range(-shake, shake)
		_flame.emitting = pad.state != LaunchPad.State.LOADING
		_rocket.visible = h < 0.98
