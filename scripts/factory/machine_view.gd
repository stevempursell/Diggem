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
var _plume: MeshInstance3D
var _plume_light: OmniLight3D
var _trail: CPUParticles3D
var _pad_smoke: CPUParticles3D
var _body: StaticBody3D
var _last_bite_seen: Array = []
var _spin_speed := 0.0
var _hum: AudioStreamPlayer3D
var _last_pad_state := -1
var _filter_lamp: MeshInstance3D
var _held_mesh: MeshInstance3D


func _ready() -> void:
	position = machine.center()
	if machine.dir >= Machine.UP:
		# A belt on a frame turned to carry up or down the slot.
		position.y += Factory.CELL * 0.5
		rotation.x = PI / 2.0 if machine.dir == Machine.UP else -PI / 2.0
	else:
		rotation.y = -machine.dir * PI / 2.0
	var model: Node3D = machine.def.model.instantiate()
	add_child(model)
	_model = model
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
		var fire: bool = (machine is Smelter and (machine as Smelter).uses_fuel()) or machine is BurnerGenerator
		var snd := "fire_loop" if fire else ("smelter_loop" if machine is Smelter else ("rig_loop" if machine is DrillRig else "machine_loop"))
		_hum = Sfx.loop_player(snd, self, -13.0 if machine is DrillRig else (-10.0 if fire else -14.0))
		# A little pitch spread so a row of the same machine doesn't phase.
		_hum.pitch_scale = randf_range(0.94, 1.06)
		_hum.position.y = 1.0

	if (machine is Smelter and (machine as Smelter).uses_fuel()) or machine is LumenGenerator:
		_make_fire()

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
		_flame.amount = 160
		_flame.lifetime = 0.8
		_flame.direction = Vector3.DOWN
		_flame.spread = 14.0
		_flame.initial_velocity_min = 10.0
		_flame.initial_velocity_max = 16.0
		_flame.gravity = Vector3.ZERO
		_flame.scale_amount_min = 0.6
		_flame.scale_amount_max = 1.8
		# Soft glowing puffs, added on top of each other so the exhaust reads
		# as one hot stream rather than a string of beads.
		Effects._meshes()
		var fm := QuadMesh.new()
		fm.size = Vector2(1.1, 1.1)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.vertex_color_use_as_albedo = true
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		mat.albedo_texture = (Effects._dust_mesh.material as StandardMaterial3D).albedo_texture
		mat.disable_fog = true
		mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		fm.material = mat
		_flame.mesh = fm
		var grad := Gradient.new()
		grad.set_color(0, Color(4.0, 2.6, 1.2, 1.0))
		grad.set_color(1, Color(0.6, 0.3, 0.15, 0.0))
		_flame.color_ramp = grad
		_flame.local_coords = false
		_flame.emitting = false
		_rocket.add_child(_flame)
		_make_launch_fx()


## The parts of a launch beyond the flame sparks: a white-hot plume, a light
## that throws the pad and the ground orange, smoke billowing out across the
## pad at ignition, and a trail that hangs in the sky after the rocket.
func _make_launch_fx() -> void:
	Effects._meshes()
	_plume = MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.42
	cone.bottom_radius = 0.06
	cone.height = 4.0
	cone.radial_segments = 10
	cone.rings = 1
	var pm := StandardMaterial3D.new()
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	pm.albedo_color = Color(3.0, 1.9, 0.9, 0.85)
	pm.cull_mode = BaseMaterial3D.CULL_DISABLED
	pm.disable_fog = true
	cone.material = pm
	_plume.mesh = cone
	_plume.position.y = -2.0
	_plume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_plume.visible = false
	_rocket.add_child(_plume)
	_plume_light = OmniLight3D.new()
	_plume_light.light_color = Color(1.0, 0.6, 0.28)
	_plume_light.light_energy = 0.0
	_plume_light.omni_range = 26.0
	_plume_light.omni_attenuation = 1.4
	_plume_light.position.y = -1.0
	_rocket.add_child(_plume_light)

	_trail = CPUParticles3D.new()
	_trail.mesh = Effects._dust_mesh
	_trail.amount = 900
	_trail.lifetime = 6.0
	_trail.direction = Vector3.DOWN
	_trail.spread = 10.0
	_trail.initial_velocity_min = 1.0
	_trail.initial_velocity_max = 3.0
	_trail.damping_min = 0.6
	_trail.damping_max = 1.2
	_trail.gravity = Vector3(0.6, 0.25, 0.2)
	_trail.scale_amount_min = 3.0
	_trail.scale_amount_max = 4.6
	var grow := Curve.new()
	grow.max_value = 5.0
	grow.add_point(Vector2(0, 1.0))
	grow.add_point(Vector2(0.3, 2.4))
	grow.add_point(Vector2(1, 4.5))
	_trail.scale_amount_curve = grow
	var tg := Gradient.new()
	tg.set_color(0, Color(0.95, 0.9, 0.84, 0.55))
	tg.set_color(1, Color(0.8, 0.78, 0.8, 0.0))
	_trail.color_ramp = tg
	_trail.local_coords = false
	_trail.emitting = false
	_trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_trail.position.y = -1.2
	_rocket.add_child(_trail)

	_pad_smoke = CPUParticles3D.new()
	_pad_smoke.mesh = Effects._dust_mesh
	_pad_smoke.amount = 320
	_pad_smoke.lifetime = 6.0
	_pad_smoke.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_pad_smoke.emission_sphere_radius = 0.8
	_pad_smoke.direction = Vector3(1, 0.12, 0)
	_pad_smoke.spread = 180.0
	_pad_smoke.flatness = 0.85
	_pad_smoke.initial_velocity_min = 3.0
	_pad_smoke.initial_velocity_max = 7.0
	_pad_smoke.damping_min = 1.6
	_pad_smoke.damping_max = 2.6
	_pad_smoke.gravity = Vector3(0.3, 0.35, 0.1)
	_pad_smoke.scale_amount_min = 3.4
	_pad_smoke.scale_amount_max = 5.2
	var swell := Curve.new()
	swell.max_value = 4.0
	swell.add_point(Vector2(0, 0.6))
	swell.add_point(Vector2(0.4, 2.2))
	swell.add_point(Vector2(1, 3.2))
	_pad_smoke.scale_amount_curve = swell
	var sg := Gradient.new()
	sg.set_color(0, Color(0.9, 0.86, 0.8, 0.55))
	sg.set_color(1, Color(0.72, 0.68, 0.66, 0.0))
	_pad_smoke.color_ramp = sg
	_pad_smoke.local_coords = false
	_pad_smoke.emitting = false
	_pad_smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pad_smoke.position.y = 0.6
	add_child(_pad_smoke)


func _update_launch_fx(pad: LaunchPad, h: float) -> void:
	var burning := pad.state != LaunchPad.State.LOADING
	var lifting := pad.state == LaunchPad.State.LAUNCHING
	# Ignition: the plume grows over the first moment, before the rocket moves.
	var ignite := clampf(pad.timer / 1.2, 0.0, 1.0) if lifting else (1.0 if burning else 0.0)
	_plume.visible = burning
	if burning:
		var flick := 0.85 + 0.15 * sin(Time.get_ticks_msec() * 0.06) * sin(Time.get_ticks_msec() * 0.023)
		_plume.scale = Vector3(flick, ignite * (0.7 + 0.6 * flick) * (1.0 + h * 2.5), flick)
		_plume.position.y = -2.0 * _plume.scale.y
	_plume_light.light_energy = (7.0 * ignite * (0.8 + 0.2 * randf())) if burning else 0.0
	# Smoke billows out from the pad while the rocket is still close to it.
	_pad_smoke.emitting = lifting and pad.timer < 3.8
	_trail.emitting = lifting and h > 0.0005 and h < 0.7


var _was_starved := false

static var _last_fuel_warn := -100000
var _smoke: CPUParticles3D
var _fire_light: OmniLight3D
var _no_fuel: Label3D
static var _smoke_mesh: Mesh


## Burners show they are lit: smoke from the top, a flickering glow at the
## mouth, and a marker overhead when they have work but no fuel.
func _make_fire() -> void:
	if _smoke_mesh == null:
		var q := QuadMesh.new()
		q.size = Vector2(0.7, 0.7)
		var dm := StandardMaterial3D.new()
		dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		# Lit like everything else, so smoke goes dark at night instead of glowing.
		dm.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
		dm.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		dm.roughness = 1.0
		dm.vertex_color_use_as_albedo = true
		dm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		dm.albedo_texture = Effects._puff_texture()
		dm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		q.material = dm
		_smoke_mesh = q
	var lumen := machine is LumenGenerator and not machine is BurnerGenerator
	_smoke = CPUParticles3D.new()
	_smoke.mesh = _smoke_mesh
	_smoke.amount = 30
	_smoke.lifetime = 3.2
	_smoke.local_coords = false
	_smoke.direction = Vector3(0.25, 1, 0.1)
	_smoke.spread = 22.0
	_smoke.randomness = 0.6
	_smoke.initial_velocity_min = 0.9
	_smoke.initial_velocity_max = 1.5
	_smoke.gravity = Vector3(0.35, 0.25, 0)
	_smoke.scale_amount_min = 0.7
	_smoke.scale_amount_max = 1.3
	var grow := Curve.new()
	grow.max_value = 3.0
	grow.add_point(Vector2(0, 0.35))
	grow.add_point(Vector2(1, 2.2))
	_smoke.scale_amount_curve = grow
	var ramp := Gradient.new()
	# Cinderite burns with a sour green tinge at the stack; lumen cells burn clean violet.
	ramp.set_color(0, Color(0.5, 0.3, 0.75, 0.5) if lumen else Color(0.42, 0.46, 0.3, 0.75))
	ramp.add_point(0.25, Color(0.2, 0.2, 0.22, 0.4) if lumen else Color(0.16, 0.15, 0.14, 0.7))
	ramp.set_color(ramp.get_point_count() - 1, Color(0.2, 0.19, 0.18, 0.0))
	_smoke.color_ramp = ramp
	# Out of the top of each model's stack (Blender x, -y swapped into Godot x, z).
	if machine is BurnerGenerator:
		_smoke.position = Vector3(0, 3.1, 0.62)
	elif machine is Smelter:
		_smoke.position = Vector3(0.42, 3.2, 0.42)
	else:
		_smoke.position = Vector3(0, machine.def.collision_height + 0.2, 0)
	_smoke.emitting = false
	_smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_smoke)
	_fire_light = OmniLight3D.new()
	_fire_light.light_color = Color(0.7, 0.45, 1.0) if lumen else Color(1.0, 0.55, 0.2)
	_fire_light.omni_range = 6.5
	_fire_light.light_energy = 0.0
	_fire_light.position = Vector3(0, 0.9, -1.0)
	add_child(_fire_light)
	_no_fuel = Label3D.new()
	_no_fuel.text = "NO FUEL"
	_no_fuel.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_no_fuel.font_size = 56
	_no_fuel.outline_size = 14
	_no_fuel.modulate = Color(1.0, 0.75, 0.2)
	_no_fuel.outline_modulate = Color(0.1, 0.07, 0.03)
	_no_fuel.pixel_size = 0.006
	_no_fuel.no_depth_test = true
	_no_fuel.position = Vector3(0, machine.def.collision_height + 1.1, 0)
	_no_fuel.visible = false
	add_child(_no_fuel)
	_collect_glow(self)


## The model's glowing parts (grill, vents), so they can go dark when the fire is out.
var _glow: Array = []  # [MeshInstance3D, surface, StandardMaterial3D, full energy]
var _glow_level := 0.0


func _collect_glow(n: Node) -> void:
	if n is MeshInstance3D and n.mesh:
		for i in n.mesh.get_surface_count():
			var m := n.mesh.surface_get_material(i) as BaseMaterial3D
			if m and m.emission_enabled:
				var own := m.duplicate() as BaseMaterial3D
				_glow.append([n, i, own, own.emission_energy_multiplier])
	for c in n.get_children():
		_collect_glow(c)


func _update_fire(delta: float) -> void:
	var lit := machine.spinning
	_smoke.emitting = lit
	var want := (1.6 + 0.7 * sin(Time.get_ticks_msec() * 0.021) * sin(Time.get_ticks_msec() * 0.0077)) if lit else 0.0
	_fire_light.light_energy = move_toward(_fire_light.light_energy, want, delta * 6.0)
	_glow_level = move_toward(_glow_level, 1.0 if lit else 0.04, delta * 2.5)
	if _build_t < 0.0:
		for g in _glow:
			var mi: MeshInstance3D = g[0]
			if mi.get_surface_override_material(g[1]) != g[2]:
				mi.set_surface_override_material(g[1], g[2])
			(g[2] as BaseMaterial3D).emission_energy_multiplier = g[3] * _glow_level
	var starved := false
	if machine is Smelter:
		var sm := machine as Smelter
		starved = sm.fuel < 1.0 and sm.recipe == null and not sm.inputs.is_empty()
	elif machine is LumenGenerator:
		var g := machine as LumenGenerator
		starved = g.fuel <= 0 and g.burn <= 0.0 and machine.factory.power_ratio < 0.99
	# Pulse, so it catches the eye across the site.
	if starved and not _was_starved and _build_t < 0.0 and Time.get_ticks_msec() - _last_fuel_warn > 8000:
		_last_fuel_warn = Time.get_ticks_msec()
		Sfx.play("ui", -6.0, 0.6)
		var lumen := machine is LumenGenerator and not machine is BurnerGenerator
		GameState.message.emit("A %s is out of fuel. Load %s with E." % [machine.def.display_name.to_lower(), "lumen cells" if lumen else "cinderite"])
	_was_starved = starved
	_no_fuel.visible = starved and _build_t < 0.0
	_no_fuel.modulate.a = 0.65 + 0.35 * sin(Time.get_ticks_msec() * 0.006)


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


const BUILD_SECONDS := 1.5
## How high a new machine hangs while it prints, before it drops into place.
const BUILD_LIFT := 0.35
## Time from the end of printing to landing.
const DROP_SECONDS := 0.16
var _model: Node3D
var _drop_t := -1.0
var _landed := false
static var _build_shader: Shader
## 0..1 while building in (rising), or taking down (falling); -1 when idle.
var _build_t := -1.0
var _build_dir := 1.0
var _build_mats: Array[ShaderMaterial] = []
var _build_meshes: Array[MeshInstance3D] = []
var _build_spark := 0.0


## Plays the build-in: the machine fills in from the ground up behind a glowing line.
func play_build() -> void:
	Sfx.play_at("print", global_position, get_parent(), -8.0, randf_range(0.9, 1.1))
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
	# A new machine prints hanging a little above its spot, then drops.
	if _model and dir > 0.0:
		_model.position.y = BUILD_LIFT
	_set_cut(0.0 if dir > 0.0 else 1.0)


func _collect_meshes(n: Node) -> void:
	if n is MeshInstance3D and n != _item_mesh:
		_build_meshes.append(n)
	for c in n.get_children():
		_collect_meshes(c)


func _set_cut(t: float) -> void:
	var base := global_position.y + (_model.position.y if _model else 0.0)
	var y := base - 0.1 + (machine.def.collision_height + 0.6) * t
	for bm in _build_mats:
		bm.set_shader_parameter("cut_y", y)
		bm.set_shader_parameter("base_y", base)
		# The hologram fades in over the first moment of a build, and out at
		# the end of a dismantle.
		bm.set_shader_parameter("holo", clampf(_build_t * 6.0, 0.0, 1.0) if _build_dir > 0.0 else clampf(_build_t * 3.0, 0.0, 1.0))


func _update_build(delta: float) -> void:
	_build_t += _build_dir * delta / BUILD_SECONDS
	var t := clampf(_build_t, 0.0, 1.0)
	# Ease so the line slows as it reaches the top.
	_set_cut(1.0 - pow(1.0 - t, 2.0))
	_build_spark -= delta
	if _build_spark <= 0.0:
		_build_spark = 0.1
		var fp := Vector2(machine.def.footprint) * Factory.CELL * 0.45
		var y := global_position.y + (_model.position.y if _model else 0.0) + (machine.def.collision_height + 0.6) * (1.0 - pow(1.0 - t, 2.0))
		var at := global_position + Vector3(randf_range(-fp.x, fp.x), 0, randf_range(-fp.y, fp.y))
		at.y = y
		Effects.weld(get_parent(), at)
	if _build_dir > 0.0 and _build_t >= 1.0:
		_build_t = -1.0
		_drop_t = 0.0
		_landed = false
		for mi in _build_meshes:
			if is_instance_valid(mi) and mi.mesh:
				for i in mi.mesh.get_surface_count():
					mi.set_surface_override_material(i, null)
		_build_mats.clear()
		_build_meshes.clear()
	elif _build_dir < 0.0 and _build_t <= 0.0:
		queue_free()


## The drop at the end of a build: falls the last few centimetres, lands with
## a thump and a ring of dust, and squashes a touch.
func _update_drop(delta: float) -> void:
	_drop_t += delta
	var k := clampf(_drop_t / DROP_SECONDS, 0.0, 1.0)
	_model.position.y = BUILD_LIFT * (1.0 - k * k)
	if k >= 1.0 and not _landed:
		_landed = true
		_land()
	# A brief squash and spring back after landing.
	var after := _drop_t - DROP_SECONDS
	if after >= 0.0:
		var squash := 0.06 * exp(-after * 14.0) * cos(after * 40.0)
		_model.scale = Vector3(1.0 + squash * 0.5, 1.0 - squash, 1.0 + squash * 0.5)
		if after > 0.4:
			_model.scale = Vector3.ONE
			_model.position.y = 0.0
			_drop_t = -1.0


func _land() -> void:
	Sfx.play_at("land", global_position, get_parent(), -2.0, randf_range(0.9, 1.1))
	Effects.dust_ring(get_parent(), global_position, Vector2(machine.def.footprint) * Factory.CELL * 0.5)


func _process(delta: float) -> void:
	if _build_t >= 0.0:
		_update_build(delta)
	if _drop_t >= 0.0 and _model:
		_update_drop(delta)
	if _smoke:
		_update_fire(delta)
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
		_update_launch_fx(pad, h)
		_rocket.visible = h < 0.98
