class_name Player
extends CharacterBody3D
## First-person engineer: walks, jetpacks, and carries three tools.
##   1 Hand drill: carves rock and collects whatever was in it.
##   2 Grader: levels one build cell at a time (cuts above, fills below with rock).
##   3 Builder: places machines on the grid.

enum Tool { DRILL, GRADER, BUILD }

const WALK := 5.0
const SPRINT := 8.5
const ACCEL := 40.0
const AIR_ACCEL := 8.0
const JUMP := 5.5
const GRAVITY := 13.0
const JET_ACCEL := 24.0
const JET_MAX_UP := 7.0
const JET_DRAIN := 9.0
const STORM_DRAIN := 2.6
const CHARGE_RATE := 30.0
## Battery energy used per point of suit power.
const SUIT_KJ_PER_POINT := 2.0
const CHARGE_RANGE := 9.0
const INTERACT_RANGE := 5.0
const GRADE_INTERVAL := 0.22
const MOUSE_SENS := 0.0028

var factory: Factory
var vt: VoxelTool
var hazards: Hazards
var lander_pos := Vector3.ZERO
var clock: DayCycle
var scanner: Scanner
var ejecta: Ejecta
var frozen := true
## Holds the drill trigger without input, for scripted clips.
var auto_fire := false

var camera: Camera3D
var tool := Tool.DRILL
var build_index := 0
var build_dir := 0
var exposed := false
var charging := false
## Shown by the HUD under the crosshair.
var aim_info := ""
var tool_hint := ""

var _pitch := 0.0
var _viewmodel: Node3D
var _vm_spinners: Array[Node3D] = []
var _vm_base := Vector3(0.2, -0.22, -0.46)
var _vm_kick := 0.0
var _bob := 0.0
## Seconds between the drill's small erosion steps.
const ERODE_STEP := 0.05
var _grind_fx := 0.0
var _burst_cool := 0.0
var _dig_budget := 0.0
var _bite_timer := 0.0
var _grade_timer := 0.0
var _grade_level = null
var _ghost: Node3D
var _ghost_def: MachineDef
var _ghost_ok := false
var _ghost_origin := Vector2i.ZERO
var _ghost_y := 0.0
## Set when the ghost targets a frame slot: placing a frame there, or mounting
## a machine in the frame. Null when placing on open ground.
var _ghost_slot = null
var _grade_marker: MeshInstance3D
var _shelter_timer := 0.0
var _jetting := false
var _empty_warned := false
var _jet_fx: CPUParticles3D
var _drill_snd: AudioStreamPlayer
var _motor_snd: AudioStreamPlayer
var _jet_snd: AudioStreamPlayer
var _step_phase := 0.0
var headlamp: SpotLight3D
var _was_night := false


func _ready() -> void:
	collision_layer = 4
	collision_mask = 1 | Factory.MACHINE_LAYER
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.8
	shape.shape = cap
	shape.position.y = 0.9
	add_child(shape)

	camera = Camera3D.new()
	camera.position.y = 1.62
	camera.fov = Settings.fov
	camera.near = 0.04
	camera.far = 1400.0
	add_child(camera)

	_viewmodel = (load("res://assets/models/hand_drill.glb") as PackedScene).instantiate()
	_viewmodel.position = _vm_base
	_viewmodel.rotation_degrees = Vector3(4, 9, 0)
	_viewmodel.scale = Vector3.ONE * 0.7
	camera.add_child(_viewmodel)
	_prepare_viewmodel(_viewmodel)

	_grade_marker = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(Factory.CELL, 0.08, Factory.CELL)
	_grade_marker.mesh = bm
	var gm := StandardMaterial3D.new()
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.albedo_color = Color(1.0, 0.75, 0.2, 0.45)
	_grade_marker.material_override = gm
	_grade_marker.top_level = true
	_grade_marker.visible = false
	add_child(_grade_marker)

	_jet_fx = CPUParticles3D.new()
	_jet_fx.amount = 24
	_jet_fx.lifetime = 0.35
	_jet_fx.direction = Vector3.DOWN
	_jet_fx.spread = 18.0
	_jet_fx.initial_velocity_min = 6.0
	_jet_fx.initial_velocity_max = 9.0
	_jet_fx.gravity = Vector3.ZERO
	var jm := SphereMesh.new()
	jm.radius = 0.08
	jm.height = 0.16
	jm.radial_segments = 6
	jm.rings = 3
	var jmat := StandardMaterial3D.new()
	jmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	jmat.albedo_color = Color(2.5, 1.4, 0.5)
	jm.material = jmat
	_jet_fx.mesh = jm
	_jet_fx.local_coords = false
	_jet_fx.position = Vector3(0, 0.9, 0.4)
	_jet_fx.emitting = false
	add_child(_jet_fx)

	_drill_snd = AudioStreamPlayer.new()
	_drill_snd.stream = Sfx.streams.get("drill_loop")
	_drill_snd.bus = "SFX"
	_drill_snd.volume_db = -7.0
	add_child(_drill_snd)
	_motor_snd = AudioStreamPlayer.new()
	_motor_snd.stream = Sfx.streams.get("motor_loop")
	_motor_snd.bus = "SFX"
	add_child(_motor_snd)
	_jet_snd = AudioStreamPlayer.new()
	_jet_snd.stream = Sfx.streams.get("jet_loop")
	_jet_snd.bus = "SFX"
	_jet_snd.volume_db = -12.0
	add_child(_jet_snd)

	headlamp = SpotLight3D.new()
	headlamp.light_color = Color(1.0, 0.93, 0.8)
	headlamp.light_energy = 3.0
	headlamp.spot_range = 34.0
	headlamp.spot_angle = 32.0
	headlamp.spot_attenuation = 0.6
	headlamp.shadow_enabled = true
	headlamp.position = Vector3(0.15, 0.1, 0)
	headlamp.visible = false
	camera.add_child(headlamp)
	Settings.changed.connect(func(): camera.fov = Settings.fov)


func _prepare_viewmodel(n: Node) -> void:
	if n is GeometryInstance3D:
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if n is Node3D and String(n.name).begins_with("Spin"):
		_vm_spinners.append(n)
	for c in n.get_children():
		_prepare_viewmodel(c)


func look_at_angles(yaw: float, pitch: float) -> void:
	rotation.y = yaw
	_pitch = pitch
	camera.rotation.x = _pitch


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var sens := MOUSE_SENS * Settings.mouse_sensitivity
		rotation.y -= event.relative.x * sens
		var dy: float = event.relative.y * (-1.0 if Settings.invert_y else 1.0)
		_pitch = clampf(_pitch - dy * sens, -1.5, 1.5)
		camera.rotation.x = _pitch
	elif event is InputEventMouseButton and event.pressed:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			get_viewport().set_input_as_handled()
			return
		if tool == Tool.BUILD:
			match event.button_index:
				MOUSE_BUTTON_LEFT: _try_place()
				MOUSE_BUTTON_RIGHT: _try_remove()
				MOUSE_BUTTON_WHEEL_UP: _cycle_build(-1)
				MOUSE_BUTTON_WHEEL_DOWN: _cycle_build(1)
	elif event.is_action_pressed("next_piece") and tool == Tool.BUILD:
		_cycle_build(1)
	elif event.is_action_pressed("prev_piece") and tool == Tool.BUILD:
		_cycle_build(-1)
	elif event.is_action_pressed("scan") and scanner:
		if not scanner.ping():
			Sfx.play("deny", -10.0)
	elif event.is_action_pressed("headlamp"):
		headlamp.visible = not headlamp.visible
		Sfx.play("ui", -8.0, 1.4 if headlamp.visible else 0.9)
	elif event.is_action_pressed("tool_drill"):
		_set_tool(Tool.DRILL)
	elif event.is_action_pressed("tool_grader"):
		_set_tool(Tool.GRADER)
	elif event.is_action_pressed("tool_build"):
		_set_tool(Tool.BUILD)
	elif event.is_action_pressed("rotate") and tool == Tool.BUILD:
		# Belts can also turn to carry up or down (only in frames).
		var turns := 6 if Db.machines[build_index].kind == &"conveyor" else 4
		build_dir = (build_dir + 1) % turns
		if build_dir == Machine.UP:
			GameState.message.emit("Belt turned to carry straight up. Mount it in a frame")
		elif build_dir == Machine.DOWN:
			GameState.message.emit("Belt turned to carry straight down. Mount it in a frame")
	elif event.is_action_pressed("rotate"):
		var hit := _aim()
		var m := _machine_from(hit)
		if m and camera.global_position.distance_to(hit.position) < INTERACT_RANGE:
			var text := m.alt_interact()
			if text:
				Sfx.play("ui", -8.0, 1.3)
				GameState.message.emit(text)
	elif event.is_action_pressed("work_order"):
		if tool == Tool.BUILD:
			_pay_work_order()
		else:
			_order_drill()
	elif event.is_action_pressed("interact"):
		_interact()
	elif event.is_action_pressed("dump_rock"):
		var n := GameState.count(&"rock")
		if n > 0:
			Sfx.play("remove", -6.0, 1.3)
			GameState.remove_item(&"rock", n)
			GameState.message.emit("Emptied %d rubble" % n)


var _vm_hidden := false


func set_viewmodel_visible(v: bool) -> void:
	_vm_hidden = not v
	_viewmodel.visible = v and tool != Tool.BUILD


func _set_tool(t: Tool) -> void:
	if t != tool and is_inside_tree():
		Sfx.play("ui", -10.0, 0.8 + 0.15 * int(t))
	tool = t
	_viewmodel.visible = t != Tool.BUILD and not _vm_hidden
	if t != Tool.BUILD:
		_clear_ghost()


func _cycle_build(step: int) -> void:
	Sfx.play("ui", -12.0, 1.2)
	build_index = wrapi(build_index + step, 0, Db.machines.size())


## True when the view is under the player's control: the mouse is
## captured, or they are playing on a controller.
func _aiming() -> bool:
	return Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or Pad.using_pad


func _pad_input(delta: float) -> void:
	var lk := Pad.look(delta) * Settings.pad_sensitivity
	if lk != Vector2.ZERO:
		rotation.y -= lk.x
		_pitch = clampf(_pitch - lk.y * (-1.0 if Settings.invert_y else 1.0), -1.5, 1.5)
		camera.rotation.x = _pitch
	# Triggers are axes, so placing on a pad goes by the action's edge here;
	# the mouse places from its click event in _unhandled_input.
	if Pad.using_pad and tool == Tool.BUILD:
		if Input.is_action_just_pressed("primary"):
			_try_place()
		elif Input.is_action_just_pressed("secondary"):
			_try_remove()


func _physics_process(delta: float) -> void:
	if frozen:
		return
	_pad_input(delta)
	_move(delta)
	_suit(delta)
	var hit := _aim(tool == Tool.BUILD)
	_update_aim_info(hit)
	match tool:
		Tool.DRILL: _use_drill(delta, hit)
		Tool.GRADER: _use_grader(delta, hit)
		Tool.BUILD: _update_ghost(hit)
	_animate_viewmodel(delta)
	_sounds()
	_auto_headlamp()


func _sounds() -> void:
	var drilling := _vm_kick > 0.5 and tool != Tool.BUILD
	if drilling != _drill_snd.playing:
		if drilling:
			_drill_snd.play()
		else:
			_drill_snd.stop()
	_drill_snd.pitch_scale = 1.0 if tool == Tool.DRILL else 0.7
	# The motor follows the bit: it winds up as you pull the trigger and
	# whines down after you let go.
	var spin01 := clampf(_vm_spin / 34.0, 0.0, 1.0)
	var motor_on := tool == Tool.DRILL and spin01 > 0.08
	if motor_on != _motor_snd.playing:
		if motor_on:
			_motor_snd.play()
		else:
			_motor_snd.stop()
	_motor_snd.pitch_scale = 0.45 + 0.65 * spin01
	_motor_snd.volume_db = lerpf(-30.0, -15.0, spin01)
	if _jetting != _jet_snd.playing:
		if _jetting:
			_jet_snd.play()
		else:
			_jet_snd.stop()


func _auto_headlamp() -> void:
	if clock == null:
		return
	var night := clock.is_night()
	if night != _was_night:
		_was_night = night
		headlamp.visible = night


func _move(delta: float) -> void:
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var wish := (transform.basis * Vector3(input.x, 0, input.y)).normalized()
	var speed := SPRINT if Input.is_action_pressed("sprint") else WALK
	var accel := ACCEL if is_on_floor() else AIR_ACCEL
	var horizontal := Vector3(velocity.x, 0, velocity.z).move_toward(wish * speed, accel * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z
	velocity.y -= GRAVITY * delta
	_jetting = false
	if is_on_floor():
		if Input.is_action_just_pressed("jump"):
			velocity.y = JUMP
	elif Input.is_action_pressed("jump") and GameState.suit_power > 0.0:
		_jetting = true
		velocity.y = minf(velocity.y + JET_ACCEL * delta, JET_MAX_UP)
		GameState.suit_power = maxf(0.0, GameState.suit_power - JET_DRAIN * delta)
	_jet_fx.emitting = _jetting
	move_and_slide()
	if global_position.y < -150.0:
		global_position = lander_pos + Vector3(0, 3, 4)
		velocity = Vector3.ZERO
	if is_on_floor() and horizontal.length() > 0.5:
		_bob += delta * horizontal.length() * 1.6
		if floori(_bob / PI) != floori(_step_phase / PI):
			Sfx.play("step", -14.0, randf_range(0.85, 1.15))
		_step_phase = _bob


func _suit(delta: float) -> void:
	_shelter_timer -= delta
	if _shelter_timer <= 0.0:
		_shelter_timer = 0.25
		var space := get_world_3d().direct_space_state
		var head := global_position + Vector3(0, 1.7, 0)
		var q := PhysicsRayQueryParameters3D.create(head, head + Vector3(0, 40, 0), 1)
		exposed = space.intersect_ray(q).is_empty()
	charging = global_position.distance_to(lander_pos) < CHARGE_RANGE
	# Away from the lander, a charged battery tops the suit up from its own store,
	# so a forward charging point costs a battery and the power to fill it.
	var from_battery: Battery = null
	if not charging:
		for m in factory.machines:
			if m is Battery and m.charge > 1.0 and global_position.distance_to(m.center()) < CHARGE_RANGE:
				from_battery = m
				charging = true
				break
	if charging:
		var before := GameState.suit_power
		GameState.suit_power = minf(GameState.max_suit_power, GameState.suit_power + CHARGE_RATE * delta)
		if from_battery:
			from_battery.charge = maxf(0.0, from_battery.charge - (GameState.suit_power - before) * SUIT_KJ_PER_POINT)
	elif exposed and hazards:
		GameState.suit_power = maxf(0.0, GameState.suit_power - STORM_DRAIN * hazards.intensity * delta)
	if GameState.suit_power <= 0.0 and not _empty_warned:
		_empty_warned = true
		GameState.message.emit("Suit power empty: no jetpack, slow drill. Recharge at the lander or a launch pad.")
	elif GameState.suit_power > 20.0:
		_empty_warned = false


## What the player is looking at. With `frames`, the empty slots inside
## frames count too (the build tool aims at them; the drill sees through).
func _aim(frames := false) -> Dictionary:
	var space := get_world_3d().direct_space_state
	var from := camera.global_position
	var to := from - camera.global_basis.z * 9.0
	var mask := 1 | Factory.MACHINE_LAYER | (Frames.AIM_LAYER if frames else 0)
	var q := PhysicsRayQueryParameters3D.create(from, to, mask, [get_rid()])
	return space.intersect_ray(q)


func _machine_from(hit: Dictionary) -> Machine:
	if hit.is_empty() or hit.collider == null:
		return null
	if hit.collider.has_meta("machine"):
		return hit.collider.get_meta("machine")
	return null


func _ejecta_from(hit: Dictionary) -> Variant:
	if hit.is_empty() or hit.collider == null or not hit.collider.has_meta("ejecta"):
		return null
	return hit.collider.get_meta("ejecta")


func _is_lander(hit: Dictionary) -> bool:
	return not hit.is_empty() and hit.collider != null and hit.collider.has_meta("lander")


func _update_aim_info(hit: Dictionary) -> void:
	aim_info = ""
	if _is_lander(hit) and camera.global_position.distance_to(hit.position) < INTERACT_RANGE:
		var req := GameState.current_request()
		aim_info = "Lander: recharges your suit. [U] pay a work order"
		if req:
			aim_info += "\n[E] hand in: " + GameState.cost_text(req.items)
		return
	var ej = _ejecta_from(hit)
	if ej != null and camera.global_position.distance_to(hit.position) < 8.0:
		if ej.kind == "ore":
			aim_info = "%s ore fall  %d units\n[LMB] dig it out" % [Db.item_name(StringName(ej.item)), ej.units]
		else:
			aim_info = ("Wrecked cargo pod" if ej.get("wreck", false) else "Supply pod from the black hole") + "\n[E] open"
		return
	var m := _machine_from(hit)
	if m and camera.global_position.distance_to(hit.position) < INTERACT_RANGE:
		aim_info = m.describe()
		if tool == Tool.BUILD:
			aim_info += "\n[RMB] take down (refunds cost)"
	elif not hit.is_empty() and tool == Tool.DRILL:
		var inside: Vector3 = hit.position - hit.normal * 0.5
		var id := Geology.material_at(inside)
		if id != &"rock":
			aim_info = Db.item_name(id)
		var hard := Geology.hardness_at(inside)
		if hard > GameState.hand_tool().hardness:
			aim_info = (aim_info + "\n" if aim_info != "" else "") + "Too hard for the %s (hardness %d)" % [GameState.hand_tool().display_name, hard]


func _use_drill(delta: float, hit: Dictionary) -> void:
	var t := GameState.hand_tool()
	tool_hint = "%s   [LMB] drill   [Q] scan   [G] empty rubble" % t.display_name
	var next := GameState.next_hand_tool()
	if next and next.unlock_tier <= GameState.tier:
		tool_hint += "\nNext drill: %s, cuts down to %s. Order it at the lander with [U]: %s" % [
			next.display_name, GameState.depth_text(next.hardness), GameState.cost_text(next.work_order)]
	_bite_timer -= delta
	if not auto_fire and (not Input.is_action_pressed("primary") or not _aiming()):
		return
	_vm_kick = 1.0
	Pad.rumble(0.12, 0.0, 0.08)
	var ej = _ejecta_from(hit)
	if ej != null:
		if ej.kind == "ore" and _bite_timer <= 0.0 and camera.global_position.distance_to(hit.position) < t.reach + 1.0:
			_bite_timer = t.interval
			# Loose ore cuts at the tool rate, at full yield.
			var got := ejecta.mine(ej, maxi(1, roundi(t.rate_m3_per_min * Settings.drill_speed() * GameState.drill_multiplier() * Digging.ORE_PER_M3 / 60.0 * t.interval)))
			Sfx.play("bite", -8.0, randf_range(1.1, 1.4))
			_collect(got)
			Effects.dig_burst(get_parent(), hit.position, hit.normal, Db.item_color(StringName(ej.item)))
		return
	if hit.is_empty() or _machine_from(hit) != null:
		return
	if camera.global_position.distance_to(hit.position) > t.reach or _bite_timer > 0.0:
		return
	# The drill wears the rock away a little every step, so the face erodes
	# smoothly while the trigger is held. Ore and rubble arrive as each cubic
	# metre of rock comes free.
	var slow := 3.0 if GameState.suit_power <= 0.0 else 1.0
	_bite_timer = ERODE_STEP
	var center: Vector3 = hit.position - hit.normal * 0.3
	var hard := Geology.hardness_at(hit.position - hit.normal * 0.5)
	if hard > t.hardness:
		_bite_timer = 0.8
		Sfx.play("deny", -10.0, 0.8)
		Effects.grind(get_parent(), hit.position, hit.normal, Color(1.0, 0.85, 0.5))
		var need := Db.hand_tools[mini(hard - 1, Db.hand_tools.size() - 1)]
		GameState.message.emit("Too hard for the %s. This needs a %s: order it at the lander with U." % [t.display_name, need.display_name])
		return
	# Carve only while the tool's rate allows it. Each carve is a light pass
	# that sinks the surface a few centimetres; a faster tool makes deeper
	# passes, and a slower one skips steps).
	_dig_budget = minf(_dig_budget + t.rate_m3_per_min * Settings.drill_speed() * GameState.drill_multiplier() / 60.0 * ERODE_STEP / slow, 0.5 * maxf(1.0, Settings.drill_speed()))
	var got := {}
	Digging.last_volume = 0.0
	Digging.last_status = Digging.OK
	if _dig_budget > 0.0:
		var strength := clampf(0.12 * maxf(1.0, _dig_budget / 0.05), 0.12, 2.0)
		got = Digging.erode(vt, center, (t.radius + 0.2) * pow(maxf(1.0, Settings.drill_speed()), 0.25), strength)
		_dig_budget -= Digging.last_volume
	if Digging.last_status == Digging.BLOCKED:
		_bite_timer = 0.6
		GameState.message.emit("That ground is holding something up. Dig further away.")
		return
	GameState.suit_power = maxf(0.0, GameState.suit_power - t.power_per_bite * 5.0 * Digging.last_volume)
	_collect(got)
	_grind_fx -= ERODE_STEP
	if _grind_fx <= 0.0:
		_grind_fx = 0.12
		var cut := Geology.material_at(hit.position - hit.normal * 0.4)
		var chip := Color(0.5, 0.45, 0.42) if cut == &"rock" else Db.item_color(cut)
		Effects.grind(get_parent(), hit.position, hit.normal, chip)
	if not got.is_empty():
		var best := &"rock"
		var best_n := 0
		for id in got:
			if id != &"rock" and got[id] > best_n:
				best = id
				best_n = got[id]
		Sfx.play("bite", -12.0, randf_range(0.85, 1.2))
		if _burst_cool <= 0.0:
			_burst_cool = 0.5
			Effects.dig_burst(get_parent(), hit.position, hit.normal, Db.item_color(best), false)
	_burst_cool -= ERODE_STEP


func _collect(got: Dictionary) -> void:
	var lost := 0
	for id in got:
		var fit := GameState.add_item(id, got[id])
		lost += got[id] - fit
		if id != &"rock" and fit > 0:
			GameState.stat("ore_dug", fit)
			GameState.picked_up.emit(id, fit)
			Sfx.play("pickup", -10.0, randf_range(0.95, 1.1))
	if lost > 0:
		GameState.message.emit("Pack full. Tip ore into a hopper or smelter.")


func _use_grader(delta: float, hit: Dictionary) -> void:
	tool_hint = "Grader   [LMB] level at this height   [RMB] cut one step lower   uses rock to fill"
	_grade_timer -= delta
	var held_l := Input.is_action_pressed("primary")
	var held_r := Input.is_action_pressed("secondary")
	if not held_l and not held_r:
		_grade_level = null
	if hit.is_empty() or _machine_from(hit) != null:
		_grade_marker.visible = false
		return
	var cell := Factory.cell_of(hit.position)
	var level: int = _grade_level if _grade_level != null else roundi(hit.position.y) - (1 if held_r else 0)
	_grade_marker.visible = true
	_grade_marker.global_position = Vector3((cell.x + 0.5) * Factory.CELL, level - 0.45, (cell.y + 0.5) * Factory.CELL)
	if not (held_l or held_r) or not _aiming():
		return
	_vm_kick = 0.6
	if _grade_level == null:
		_grade_level = level
	if _grade_timer > 0.0:
		return
	_grade_timer = GRADE_INTERVAL
	var lo := Vector2i(cell.x * 2, cell.y * 2)
	var f := factory
	if f.machine_in(cell) != null or f.undermines(Vector3(lo.x + 1, _grade_level, lo.y + 1), 0.5):
		GameState.message.emit("Can't grade under something that's built.")
		_grade_timer = 0.8
		return
	# The far edge voxels belong to the next cell: leave them if a machine stands there.
	var hi := lo + Vector2i(2, 2)
	if f.machine_in(cell + Vector2i(1, 0)) or f.machine_in(cell + Vector2i(1, 1)):
		hi.x -= 1
	if f.machine_in(cell + Vector2i(0, 1)):
		hi.y -= 1
	var r := Digging.grade(vt, lo, hi, _grade_level, GameState.count(&"rock"))
	_collect(r.got)
	if r.filled > 0:
		GameState.remove_item(&"rock", r.filled)
	elif r.get("holes", 0) > 0:
		GameState.message.emit("Need %d rock to fill under this cell" % r.holes)
	if not r.got.is_empty():
		Effects.dig_burst(get_parent(), hit.position, hit.normal, Db.item_color(&"rock"), false)


func _clear_ghost() -> void:
	if _ghost:
		_ghost.queue_free()
		_ghost = null
		_ghost_def = null


func _update_ghost(hit: Dictionary) -> void:
	var def: MachineDef = Db.machines[build_index]
	# Only belts turn up or down; anything else picked keeps a flat facing.
	if build_dir >= Machine.UP and def.kind != &"conveyor":
		build_dir = 0
	var cost: Array[String] = []
	for id in def.cost:
		cost.append("%s %d/%d" % [Db.item_name(id), GameState.count(id), def.cost[id]])
	tool_hint = "Build: %s   (%s)\n[Wheel] choose  [R] rotate  [LMB] place  [RMB] take down" % [def.display_name, ", ".join(cost)]
	if def.unlock_tier <= GameState.tier and not GameState.is_unlocked(def):
		tool_hint = "%s needs a work order: %s\nPay it at the lander with [U]" % [def.display_name, GameState.cost_text(def.work_order)]
	if _ghost_def != def:
		_clear_ghost()
		_ghost = Factory.make_ghost(def)
		_ghost.top_level = true
		add_child(_ghost)
		_ghost_def = def
	if hit.is_empty() or _machine_from(hit) != null:
		_ghost.visible = false
		_ghost_ok = false
		return
	_ghost.visible = true
	var check: Dictionary
	var frame_slot = hit.collider.get_meta("frame_slot") if hit.collider and hit.collider.has_meta("frame_slot") else null
	_ghost_slot = null
	if def.kind == &"frame":
		# Next to the frame you point at, or on the face of the rock.
		var s: Vector3i
		if frame_slot != null:
			s = frame_slot + Vector3i(hit.normal.round())
		else:
			s = Frames.slot_of(hit.position + hit.normal * 0.9)
		_ghost_slot = s
		check = factory.frames.can_place(s)
		if check.ok and not GameState.can_afford(def.cost):
			check = {"ok": false, "reason": "Not enough materials"}
		check["y"] = s.y * Factory.CELL
		_ghost_origin = Vector2i(s.x, s.z)
	elif frame_slot != null:
		_ghost_slot = frame_slot
		_ghost_origin = Vector2i(frame_slot.x, frame_slot.z)
		check = factory.check_in_frame(def, frame_slot, build_dir)
	else:
		_ghost_origin = Factory.origin_for(def, hit.position)
		check = factory.check_placement(def, _ghost_origin, hit.position.y)
		if check.ok and build_dir >= Machine.UP:
			check = {"ok": false, "y": check.y, "reason": "A belt only carries up or down in a frame. Press [R] to turn it flat"}
	_ghost_ok = check.ok
	_ghost_y = check.y
	_ghost.global_position = Vector3((_ghost_origin.x + def.footprint.x * 0.5) * Factory.CELL, check.y,
		(_ghost_origin.y + def.footprint.y * 0.5) * Factory.CELL)
	_ghost.rotation = Vector3.ZERO
	if def.footprint == Vector2i.ONE and def.kind != &"frame":
		if build_dir >= Machine.UP:
			_ghost.rotation.x = PI / 2.0 if build_dir == Machine.UP else -PI / 2.0
			_ghost.global_position.y += Factory.CELL * 0.5
		else:
			_ghost.rotation.y = -build_dir * PI / 2.0
	Factory.set_ghost_color(_ghost, Color(0.3, 1.0, 0.5, 0.45) if check.ok else Color(1.0, 0.3, 0.25, 0.45))
	if not check.ok:
		tool_hint += "\n" + check.reason


func _try_place() -> void:
	if _ghost_def == null or not _ghost_ok:
		Sfx.play("deny", -8.0)
		return
	if not GameState.pay(_ghost_def.cost):
		Sfx.play("deny", -8.0)
		GameState.message.emit("Not enough materials for the %s" % _ghost_def.display_name.to_lower())
		return
	if _ghost_def.kind == &"frame":
		factory.frames.place(_ghost_slot)
		Sfx.play_at("place", Vector3(_ghost.global_position), get_parent())
		GameState.stat("frames")
		return
	var placed := factory.place(_ghost_def, _ghost_origin, build_dir, _ghost_y)
	if placed:
		factory.views[placed].play_build()
	Sfx.play_at("place", Vector3(_ghost.global_position), get_parent())


func _try_remove() -> void:
	var hit := _aim(true)
	if not hit.is_empty() and hit.collider and hit.collider.has_meta("frame_slot"):
		var why: String = factory.frames.remove(hit.collider.get_meta("frame_slot"))
		if why != "":
			Sfx.play("deny", -8.0)
			GameState.message.emit(why)
			return
		var back: Dictionary = Db.machine(&"frame").cost
		for id in back:
			GameState.add_item(id, back[id])
		Sfx.play_at("remove", hit.position, get_parent())
		GameState.message.emit("Took down the frame")
		return
	var m := _machine_from(hit)
	if m:
		var need := factory.refund_count(m)
		if need > GameState.pack_space():
			Sfx.play("deny", -8.0)
			GameState.message.emit("Need %d free pack space to take that down (have %d)" % [need, GameState.pack_space()])
			return
		Sfx.play_at("remove", m.center(), get_parent())
		factory.remove(m)
		GameState.message.emit("Took down the %s" % m.def.display_name.to_lower())


## Work orders are paid at the lander, for the machine picked in the build menu.
const ORDER_RANGE := 14.0


func _pay_work_order() -> void:
	var def: MachineDef = Db.machines[build_index]
	if def.work_order.is_empty() or GameState.is_unlocked(def):
		GameState.message.emit("%s needs no work order" % def.display_name)
		return
	if Vector2(global_position.x - lander_pos.x, global_position.z - lander_pos.z).length() > ORDER_RANGE:
		Sfx.play("deny", -8.0)
		GameState.message.emit("Work orders are paid at the lander. Head back to it and press U.")
		return
	var before := GameState.is_unlocked(def)
	GameState.message.emit(GameState.pay_order(def))
	Sfx.play("place" if GameState.is_unlocked(def) and not before else "deny", -6.0)


## U outside build mode: pay for the next drill at the lander.
func _order_drill() -> void:
	if GameState.next_hand_tool() == null:
		return
	if Vector2(global_position.x - lander_pos.x, global_position.z - lander_pos.z).length() > ORDER_RANGE:
		Sfx.play("deny", -8.0)
		GameState.message.emit("Drills are ordered at the lander. Head back to it and press U.")
		return
	var before := GameState.hand_tool()
	GameState.message.emit(GameState.order_drill())
	if GameState.hand_tool() != before:
		Sfx.play("place", -6.0)
		_set_tool(tool)
	else:
		Sfx.play("deny", -6.0)


func _interact() -> void:
	# The drill dips out of the way for a moment, as if the free hand reaches in.
	_vm_use = 1.0
	var hit := _aim()
	var ej = _ejecta_from(hit)
	if ej != null and camera.global_position.distance_to(hit.position) < 8.0:
		Sfx.play("ui", -8.0, 1.1)
		GameState.message.emit(ejecta.interact(ej))
		return
	if _is_lander(hit) and camera.global_position.distance_to(hit.position) < INTERACT_RANGE:
		var said := GameState.hand_in_request()
		Sfx.play("ui", -8.0, 1.1)
		GameState.message.emit(said if said != "" else "No request open. Control will call when there is one.")
		return
	var m := _machine_from(hit)
	if m and camera.global_position.distance_to(hit.position) < INTERACT_RANGE:
		var text := m.interact()
		Sfx.play("ui", -8.0, 1.1)
		if text:
			GameState.message.emit(text)


var _vm_spin := 0.0
## 1 just after pressing E, falling to 0: the drill dips aside.
var _vm_use := 0.0
var _vm_lean := 0.0
var _vm_sway := Vector2.ZERO
var _vm_last_look := Vector2.ZERO


func _animate_viewmodel(delta: float) -> void:
	_vm_kick = move_toward(_vm_kick, 0.0, delta * 4.0)
	var drilling := _vm_kick > 0.5 and tool != Tool.BUILD
	# The bit winds up over a moment and coasts down when you let go.
	_vm_spin = move_toward(_vm_spin, 34.0 if drilling else 1.5, delta * (70.0 if drilling else 22.0))
	for s in _vm_spinners:
		s.rotate_object_local(Vector3.FORWARD, _vm_spin * delta)
	var load := clampf(_vm_spin / 34.0, 0.0, 1.0) * (1.0 if drilling else 0.4)
	# Lean into the cut and chatter with the bit.
	_vm_lean = lerpf(_vm_lean, 1.0 if drilling else 0.0, minf(1.0, delta * 6.0))
	var shake := Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * 0.007 * load
	var bob := Vector3(sin(_bob) * 0.012, absf(cos(_bob)) * 0.014, 0)
	# Lag a touch behind the view when turning, so the tool has weight.
	var look := Vector2(rotation.y, camera.rotation.x)
	var turn := Vector2(wrapf(look.x - _vm_last_look.x, -PI, PI), look.y - _vm_last_look.y) / maxf(delta, 0.001)
	_vm_last_look = look
	_vm_sway = _vm_sway.lerp(Vector2(clampf(turn.x, -6, 6), clampf(turn.y, -6, 6)) * 0.006, minf(1.0, delta * 8.0))
	_vm_use = move_toward(_vm_use, 0.0, delta * 3.2)
	var dip := sin(_vm_use * PI)
	_viewmodel.position = _vm_base + bob + shake + Vector3(_vm_sway.x + 0.05 * dip, -_vm_sway.y - 0.09 * dip, 0.025 * _vm_lean)
	_viewmodel.rotation_degrees = Vector3(4.0 - 3.0 * _vm_lean - 14.0 * dip + randf_range(-0.6, 0.6) * load, 9.0 + _vm_sway.x * 120.0 - 10.0 * dip, randf_range(-0.8, 0.8) * load + 8.0 * dip)
	# A faint buzz through the view itself while cutting.
	camera.h_offset = randf_range(-1, 1) * 0.0025 * load * float(drilling)
	camera.v_offset = randf_range(-1, 1) * 0.0025 * load * float(drilling)
