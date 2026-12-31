class_name Ejecta
extends Node3D
## Now and then the Hollow throws something back out. A streak crosses the sky,
## Lattice Control calls it in, a compass marker appears, and a minute later it
## lands 200-600 m from the pod, never near anything the player built.
##   Ore fall: a boulder of ore to dig out by hand.
##   Supply pod: lost Lattice cargo (delivery parts), sometimes pack space and a log.
## Anomalies (timed Shearite shards) wait for Shearite to exist.
## Starts after the first launch; Strain sets how often.

const FIRST_DELAY := 240.0
## Shearite only exists in what falls out of the black hole, from this tier.
const SHEARITE_TIER := 4
## Falls come this much more often once Shearite is in them.
const SHEARITE_PACE := 0.6
const FALL_SECONDS := 60.0
const MAX_WAITING := 3
const SHOW_RANGE := 150.0  # a landed drop is built once the player is this close

var player: Player
var factory: Factory
var lander_pos := Vector3.ZERO
var time_left := FIRST_DELAY
var drops: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()
var _check := 0.0

const LOGS := [
	"Breaker log, K. Oduya, day 41. Third pod this month came back out of the hole. Stamped with a shipment number we haven't sent yet. Control says ignore it. I'm keeping it.",
	"Breaker log, unsigned. The ground hums before a quake. You feel it in your teeth. Get off the slope.",
	"Breaker log, M. Halloran. Lumenite under twelve metres. Cut slow and watch the walls go violet. Best part of this job.",
	"Breaker log, K. Oduya, day 77. The Hollow is bigger every time I look up. Control says that's the Strain. I say it's looking back.",
	"Breaker log, T. Vey. Whoever finds this: the pad charges your suit too. Took me a week to notice.",
	"Lattice manifest 7-114, partial. Contents: field parts, assorted. Status: lost in transit, 4 years ago. Recovered: Brink.",
]


func _ready() -> void:
	_rng.randomize()


func _process(delta: float) -> void:
	if player == null or player.frozen:
		return
	if GameState.tier >= 1:
		time_left -= delta
		if time_left <= 0.0:
			time_left = lerpf(2400.0, 1200.0, GameState.strain01()) * _rng.randf_range(0.85, 1.15)
			if GameState.tier >= SHEARITE_TIER:
				time_left *= SHEARITE_PACE
			if _waiting() < MAX_WAITING:
				launch()
	for d in drops:
		if not d.landed:
			d.eta -= delta
			_move_streak(d)
			if d.eta <= 0.0:
				_land(d)
	_check -= delta
	if _check <= 0.0:
		_check = 1.0
		for d in drops:
			if d.landed and not d.has("node") and player.global_position.distance_to(d.pos) < SHOW_RANGE:
				_build(d)


func _waiting() -> int:
	# The wreck is not from the hole, so it does not hold back what falls out of it.
	return drops.filter(func(d): return not d.get("wreck", false)).size()


## Starts a drop. `dist` and `eta` are only overridden by tests and screenshots.
func launch(dist := -1.0, eta := FALL_SECONDS, kind := "") -> Dictionary:
	var kind_forced_shearite := kind == "shearite"
	if kind_forced_shearite:
		kind = "ore"
	if kind == "":
		kind = "ore" if _rng.randf() < 0.625 else "pod"
	var pos := Vector3.INF
	for i in 30:
		var ang := _rng.randf() * TAU
		var r := dist if dist > 0.0 else _rng.randf_range(200.0, 600.0)
		var p := lander_pos + Vector3(cos(ang), 0, sin(ang)) * r
		if dist > 0.0:
			p = player.global_position + Vector3(cos(ang), 0, sin(ang)) * r
		if not _near_base(p, 100.0 if dist < 0.0 else 12.0):
			pos = p
			break
	if pos == Vector3.INF:
		return {}
	var d := {"kind": kind, "pos": pos, "eta": eta, "landed": false, "cratered": false}
	if kind == "ore":
		var ores: Array[StringName] = [&"ferrite_ore", &"malachite_ore"]
		if GameState.tier >= 2:
			ores.append(&"lumenite_ore")
		d.item = String(ores[_rng.randi() % ores.size()])
		d.units = _rng.randi_range(1000, 3000)
		# From tier 4 half the ore falls are Shearite: the only place it comes
		# from, so the factory can't simply be buried out of the sky's reach.
		if GameState.tier >= SHEARITE_TIER and (kind_forced_shearite or _rng.randf() < 0.5):
			d.item = "shearite_ore"
			d.units = _rng.randi_range(160, 320)
		d.total = d.units
	else:
		d.bonus = _rng.randf() < 0.2
		d.log = LOGS[_rng.randi() % LOGS.size()]
	drops.append(d)
	_make_streak(d)
	Sfx.play("launch", -10.0, 0.6)
	GameState.radio.emit("Something just came back out of the hole, Breaker. Don't ask me how. It's coming down %s of your pod. I've put it on your compass." % _compass(pos - lander_pos))
	return d


const WRECK_OFFSET := Vector3(-45, 0, -60)
const WRECK_FUEL := 30
const WRECK_LOG := "Breaker log, T. Vey, last entry. Pod's holed and I'm not carrying this lot back. Whoever comes next: keep the burners fed, and get the solar order paid before your first night."


## The last Breaker's cargo pod, lying a walk from the lander from the first
## minute: a reason to leave the landing site, paid in fuel and pack space.
func place_wreck() -> Dictionary:
	var d := {"kind": "pod", "pos": lander_pos + WRECK_OFFSET, "eta": 0.0, "landed": true,
		"cratered": false, "bonus": true, "log": WRECK_LOG, "wreck": true}
	drops.append(d)
	return d


func _near_base(p: Vector3, r: float) -> bool:
	if Vector2(p.x - lander_pos.x, p.z - lander_pos.z).length() < r:
		return true
	for m in factory.machines:
		var c := m.center()
		if Vector2(p.x - c.x, p.z - c.z).length() < r:
			return true
	return false


func _compass(v: Vector3) -> String:
	var a := fposmod(rad_to_deg(atan2(v.x, -v.z)), 360.0)
	return ["north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west"][int(round(a / 45.0)) % 8]


# ---------------------------------------------------------------------------
# The streak


func _make_streak(d: Dictionary) -> void:
	var n := Node3D.new()
	var core := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 3.0
	sm.height = 6.0
	sm.radial_segments = 8
	sm.rings = 4
	core.mesh = sm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(3.0, 2.2, 3.5)
	mat.disable_fog = true
	core.material_override = mat
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(core)
	var trail := CPUParticles3D.new()
	trail.amount = 80
	trail.lifetime = 2.5
	trail.local_coords = false
	trail.gravity = Vector3.ZERO
	trail.initial_velocity_min = 0.0
	trail.initial_velocity_max = 2.0
	trail.scale_amount_min = 3.0
	trail.scale_amount_max = 6.0
	var tm := SphereMesh.new()
	tm.radius = 1.0
	tm.height = 2.0
	tm.radial_segments = 6
	tm.rings = 3
	var tmat := StandardMaterial3D.new()
	tmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tmat.vertex_color_use_as_albedo = true
	tmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tmat.disable_fog = true
	tm.material = tmat
	trail.mesh = tm
	var g := Gradient.new()
	g.set_color(0, Color(1.6, 1.0, 1.8, 0.9))
	g.set_color(1, Color(0.6, 0.3, 0.8, 0.0))
	trail.color_ramp = g
	n.add_child(trail)
	add_child(n)
	d.streak = n
	_move_streak(d)


func _streak_start(d: Dictionary) -> Vector3:
	return d.pos + SkyRig.HOLE_DIR * 1400.0


func _move_streak(d: Dictionary) -> void:
	if not d.has("streak"):
		return
	var t := 1.0 - clampf(d.eta / FALL_SECONDS, 0.0, 1.0)
	# Slow at first, falling fast at the end.
	var e := t * t * t
	var target: Vector3 = d.pos + Vector3(0, 0, 0)
	if d.has("ground"):
		target.y = d.ground
	(d.streak as Node3D).global_position = _streak_start(d).lerp(target, e)


func _land(d: Dictionary) -> void:
	d.landed = true
	if d.has("streak"):
		var n: Node3D = d.streak
		d.erase("streak")
		get_tree().create_timer(2.5).timeout.connect(n.queue_free)
		(n.get_child(0) as Node3D).visible = false
		(n.get_child(1) as CPUParticles3D).emitting = false
	var near := player.global_position.distance_to(d.pos)
	Sfx.play("impact", lerpf(-2.0, -24.0, clampf(near / 600.0, 0.0, 1.0)), randf_range(0.9, 1.1))
	if near < SHOW_RANGE:
		_build(d)


# ---------------------------------------------------------------------------
# On the ground


func _ground(p: Vector3) -> Variant:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, 110, p.z), Vector3(p.x, -110, p.z), 1)
	var hit := space.intersect_ray(q)
	return hit.position.y if hit else null


func _build(d: Dictionary) -> void:
	var g = _ground(d.pos)
	if g == null:
		return
	d.pos.y = g
	if not d.cratered:
		d.cratered = true
		var vt := factory.voxel_tool
		# No crater if it would undermine something the player built nearby.
		if not factory.undermines(d.pos + Vector3(0, 1.0, 0), 5.0):
			vt.mode = VoxelTool.MODE_REMOVE
			vt.do_sphere(d.pos + Vector3(0, 1.0, 0), 5.0)
		Effects.dig_burst(get_parent(), d.pos, Vector3.UP, Color(0.5, 0.45, 0.42), false)
		g = _ground(d.pos)
		if g != null:
			d.pos.y = g
	var scene: PackedScene = load("res://assets/models/boulder.glb" if d.kind == "ore" else "res://assets/models/supply_pod.glb")
	var model: Node3D = scene.instantiate()
	var root := Node3D.new()
	root.add_child(model)
	add_child(root)
	root.global_position = d.pos + (Vector3(0, 0.6, 0) if d.kind == "ore" else Vector3(0, -0.3, 0))
	root.rotation.y = _rng.randf() * TAU
	if d.kind == "pod":
		root.rotation.x = 0.25
		root.scale = Vector3.ONE * 1.4
	if d.get("wreck", false):
		root.rotation.x = 0.7
		_smoke_column(d.pos)
	var body := StaticBody3D.new()
	body.collision_layer = Factory.MACHINE_LAYER
	body.collision_mask = 0
	body.set_meta("ejecta", d)
	var cs := CollisionShape3D.new()
	if d.kind == "ore":
		var sph := SphereShape3D.new()
		sph.radius = 2.4
		cs.shape = sph
	else:
		var cap := CapsuleShape3D.new()
		cap.radius = 1.0
		cap.height = 3.2
		cs.shape = cap
		cs.position.y = 1.5
	body.add_child(cs)
	root.add_child(body)
	var lamp := OmniLight3D.new()
	lamp.omni_range = 9.0
	lamp.light_energy = 1.2
	lamp.position.y = 2.5
	root.add_child(lamp)
	if d.kind == "ore":
		var col := Db.item_color(StringName(d.item))
		lamp.light_color = col
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = 2.2
		_tint_crystals(model, m)
		_scale_boulder(d, root)
	else:
		lamp.light_color = Color(1.0, 0.6, 0.25) if d.get("wreck", false) else Color(0.4, 1.0, 0.5)
	d.node = root


## A tall dark smoke column over the wreck, so it can be found by eye.
func _smoke_column(at: Vector3) -> void:
	Effects._meshes()
	var q := QuadMesh.new()
	q.size = Vector2(2.6, 2.6)
	var m := (Effects._dust_mesh.material as StandardMaterial3D).duplicate() as StandardMaterial3D
	m.disable_fog = true  # fog would wash it out at exactly the range it is meant to be seen from
	q.material = m
	var p := CPUParticles3D.new()
	p.mesh = q
	p.amount = 70
	p.lifetime = 11.0
	p.preprocess = 11.0
	p.local_coords = false
	p.direction = Vector3(0.1, 1, 0.04)
	p.spread = 4.0
	p.initial_velocity_min = 2.6
	p.initial_velocity_max = 3.4
	p.gravity = Vector3(0.22, 0, 0.08)
	p.scale_amount_min = 0.8
	p.scale_amount_max = 1.3
	var grow := Curve.new()
	grow.max_value = 3.0
	grow.add_point(Vector2(0, 0.5))
	grow.add_point(Vector2(1, 2.6))
	p.scale_amount_curve = grow
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.07, 0.065, 0.06, 0.95))
	ramp.add_point(0.6, Color(0.12, 0.11, 0.1, 0.8))
	ramp.set_color(ramp.get_point_count() - 1, Color(0.18, 0.17, 0.16, 0.0))
	p.color_ramp = ramp
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	p.global_position = at + Vector3(0, 1.5, 0)
	p.set_meta("wreck_smoke", true)


func _tint_crystals(n: Node, m: Material) -> void:
	if n is MeshInstance3D and String(n.name).begins_with("Crystal"):
		n.material_override = m
	for c in n.get_children():
		_tint_crystals(c, m)


func _scale_boulder(d: Dictionary, root: Node3D) -> void:
	var full := lerpf(1.1, 1.6, clampf((d.total - 1000) / 2000.0, 0.0, 1.0))
	root.scale = Vector3.ONE * full * lerpf(0.35, 1.0, pow(float(d.units) / float(d.total), 0.333))


## The hand drill bit into an ore fall. Returns what came out.
func mine(d: Dictionary, bite: int) -> Dictionary:
	var n := mini(bite, d.units)
	d.units -= n
	if d.units <= 0:
		_remove(d)
		GameState.message.emit("Ore fall cleared.")
	elif d.has("node"):
		_scale_boulder(d, d.node)
	return {StringName(d.item): n}


## The player pressed E on a drop.
func interact(d: Dictionary) -> String:
	if d.kind == "ore":
		return "%s ore fall, %d units left. Dig it out with the hand drill." % [Db.item_name(StringName(d.item)), d.units]
	var got: Array[String] = []
	if d.get("wreck", false):
		var fuel := GameState.add_item(&"cinderite_ore", WRECK_FUEL)
		if fuel > 0:
			got.append("%d %s" % [fuel, Db.item_name(&"cinderite_ore")])
		for c in get_children():
			if c.has_meta("wreck_smoke"):
				(c as CPUParticles3D).emitting = false
				get_tree().create_timer(10.0).timeout.connect(c.queue_free)
	var req := GameState.current_requirements()
	for id in req:
		var n := int(ceil(req[id] * 0.05))
		var fit := GameState.add_item(id, n)
		if fit > 0:
			got.append("%d %s" % [fit, Db.item_name(id)])
	if d.bonus:
		GameState.pack_bonus += 50
		got.append("a pack expansion (+50 space)")
	_remove(d)
	GameState.radio.emit(d.log)
	return "Supply pod opened: " + (", ".join(got) if got else "empty")


func _remove(d: Dictionary) -> void:
	if d.has("node"):
		(d.node as Node3D).queue_free()
	drops.erase(d)


## Compass markers: [position, label].
func markers() -> Array:
	var out := []
	for d in drops:
		var label := "Ore fall" if d.kind == "ore" else ("Wrecked pod" if d.get("wreck", false) else "Supply pod")
		if not d.landed:
			label = "Incoming"
		out.append([d.pos, label])
	return out


func save_state() -> Dictionary:
	var list := []
	for d in drops:
		var c := d.duplicate()
		c.erase("node")
		c.erase("streak")
		c.pos = [d.pos.x, d.pos.y, d.pos.z]
		list.append(c)
	return {"time_left": time_left, "drops": list}


func load_state(s: Dictionary) -> void:
	time_left = s.get("time_left", FIRST_DELAY)
	for d in drops:
		_remove(d)
	drops.clear()
	for c in s.get("drops", []):
		var d: Dictionary = c
		var p: Array = d.pos
		d.pos = Vector3(p[0], p[1], p[2])
		if d.has("units"):
			d.units = int(d.units)
			d.total = int(d.total)
		drops.append(d)
		if not d.landed:
			_make_streak(d)
