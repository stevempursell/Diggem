extends Node3D
## Builds the prototype world in code: sky, storms, terrain, the lander, the
## first launch pad, the player and the HUD.
##
## Command-line options (after `--`):
##   --shot=PATH        save a screenshot after --wait seconds, then quit
##   --wait=SECONDS     how long to wait before the screenshot (default 4)
##   --cam=x,y,z,yaw,pitch   start the player here (degrees)
##   --demo             build a small working factory next to the landing site
##   --storm            start in a full ion storm
##   --tool=N           start holding tool N (1-3)
##   --run=SECONDS      let the factory run this long before the screenshot
##   --autotest         headless check of digging and the factory; prints results
## Debug keys: F9 demo factory, F10 next storm phase, F11 free ore.

const LANDER_POS := Vector3(-9, 0, -3)
const PAD_ORIGIN := Vector2i(1, -5)

var terrain: VoxelTerrain
var factory: Factory
var player: Player
var hud: Hud
var sky: SkyRig
var hazards: Hazards
var _args := {}
var _ready_done := false
var _demo_built := false


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		_args[kv[0]] = kv[1] if kv.size() > 1 else ""

	sky = SkyRig.new()
	add_child(sky)
	hazards = Hazards.new()
	hazards.sky = sky
	add_child(hazards)

	terrain = TerrainBuilder.build()
	add_child(terrain)
	factory = Factory.new()
	factory.name = "Factory"
	add_child(factory)
	factory.setup(terrain)

	_make_lander()

	player = Player.new()
	player.name = "Player"
	player.factory = factory
	player.vt = factory.voxel_tool
	player.hazards = hazards
	player.lander_pos = LANDER_POS
	add_child(player)
	player.global_position = Vector3(0, 0.2, 7)
	player.look_at_angles(deg_to_rad(8), deg_to_rad(4))
	# The viewer makes the terrain load and mesh around the player.
	var viewer := VoxelViewer.new()
	viewer.view_distance = TerrainBuilder.VIEW_DISTANCE
	viewer.view_distance_vertical_ratio = 0.5
	player.add_child(viewer)

	if _args.has("cam"):
		var c: PackedFloat64Array = PackedFloat64Array(Array(_args.cam.split(",")).map(func(s): return float(s)))
		player.global_position = Vector3(c[0], c[1], c[2])
		player.look_at_angles(deg_to_rad(c[3]), deg_to_rad(c[4]))
	if _args.has("tool"):
		player._set_tool(int(_args.tool) - 1 as Player.Tool)
	if _args.has("storm"):
		hazards.phase = Hazards.Phase.STORM
		hazards.time_left = 999.0
		hazards.intensity = 1.0

	hud = Hud.new()
	hud.player = player
	hud.hazards = hazards
	add_child(hud)
	if not _args.has("autotest"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _make_lander() -> void:
	var lander: Node3D = (load("res://assets/models/lander.glb") as PackedScene).instantiate()
	lander.position = LANDER_POS
	lander.rotation.y = deg_to_rad(-30)
	add_child(lander)
	var body := StaticBody3D.new()
	body.collision_layer = Factory.MACHINE_LAYER
	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 1.6
	cyl.height = 3.8
	shape.shape = cyl
	shape.position.y = 2.1
	body.add_child(shape)
	lander.add_child(body)
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(0.4, 0.9, 1.0)
	lamp.light_energy = 1.5
	lamp.omni_range = 7.0
	lamp.position = Vector3(-1.2, 2.6, 1.2)
	lander.add_child(lamp)


func _process(_delta: float) -> void:
	if not _ready_done:
		var area := AABB(player.global_position - Vector3(12, 6, 12), Vector3(24, 12, 24))
		if terrain.is_area_meshed(area):
			_ready_done = true
			_on_world_ready()


func _on_world_ready() -> void:
	# The lander came with one launch pad, set down on the flat landing site.
	factory.place(Db.machine(&"launch_pad"), PAD_ORIGIN, 0, 0.0)
	if _args.has("demo"):
		build_demo()
	player.frozen = false
	hud.hide_loading()
	GameState.message.emit("Landed. Dig out ore with the hand drill, smelt it, and launch it from the pad. F1 for controls.")
	if _args.has("autotest"):
		_autotest()
	elif _args.has("shot"):
		_screenshot()


func build_demo() -> void:
	if _demo_built:
		return
	_demo_built = true
	# Drill boring west, ore runs east along conveyors into a smelter,
	# then north to the launch pad.
	var place := func(id: StringName, c: Vector2i, d: int) -> void:
		factory.place(Db.machine(id), c, d, 0.0)
	place.call(&"drill_rig", Vector2i(-5, 3), 3)
	for x in [-4, -3, -1]:
		place.call(&"conveyor", Vector2i(x, 3), 1)
	place.call(&"hopper", Vector2i(-2, 3), 1)
	# Prime the hopper so the line runs at once.
	var hop: Hopper = factory.machine_at(Vector2i(-2, 3))
	hop._store(&"ferrite_ore", 40)
	hop._store(&"malachite_ore", 20)
	place.call(&"smelter", Vector2i(0, 3), 1)
	place.call(&"conveyor", Vector2i(1, 3), 0)
	for z in [2, 1, 0, -1, -2, -3]:
		place.call(&"conveyor", Vector2i(1, z), 0)
	GameState.message.emit("Demo factory built.")


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_F9: build_demo()
			KEY_F10: hazards.advance()
			KEY_F11:
				for id in [&"ferrite_ore", &"malachite_ore", &"lumenite_ore", &"rock"]:
					GameState.add_item(id, 50)


func _screenshot() -> void:
	if _args.has("carve"):
		var cam := player.camera
		var q := PhysicsRayQueryParameters3D.create(cam.global_position, cam.global_position - cam.global_basis.z * 60.0, 1)
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if hit:
			for i in 7:
				Digging.bite(factory.voxel_tool, hit.position - cam.global_basis.z * i * 1.2 + Vector3(randf_range(-1, 1), randf_range(-1, 1), 0), 2.2)
	if _args.has("run"):
		await get_tree().create_timer(float(_args.run)).timeout
	await get_tree().create_timer(float(_args.get("wait", "4"))).timeout
	var path: String = _args.shot
	get_viewport().get_texture().get_image().save_png(path)
	print("saved ", path)
	get_tree().quit()


## Headless check: dig, count what came out, run a factory, launch a delivery.
func _autotest() -> void:
	await get_tree().physics_frame
	var ok := true
	print("--- autotest ---")
	# 1. Hand-dig straight down at a few spots and tally what came out.
	var total := {}
	for i in 12:
		var p := Vector3(-14 + i * 2.5, -1.0 - i * 0.8, 12)
		var got := Digging.bite(factory.voxel_tool, p, 1.6)
		for id in got:
			total[id] = total.get(id, 0) + got[id]
	print("dug: ", total)
	if total.get(&"rock", 0) == 0:
		print("FAIL: digging returned no rock")
		ok = false
	# 2. Grade a cell and check it reads as level.
	await get_tree().create_timer(0.5).timeout
	var g := Digging.grade(factory.voxel_tool, Vector2i(30, 30), Vector2i(32, 32), 0, 999)
	print("grade: ", g)
	# 2b. Grade a sloped cell out in the hills and check a smelter can go on it.
	var cell := Vector2i(20, 6)
	var before = null
	GameState.add_item(&"ferrite_ore", 20); GameState.add_item(&"malachite_ore", 10)
	for cx in range(12, 40):
		var h = null
		for probe in [70.0, 56.0, 42.0, 28.0, 14.0, 0.0]:
			if h == null:
				h = factory.ground_height(cx * 2 + 1, 13.0, probe)
		if h != null and not factory.check_placement(Db.machine(&"smelter"), Vector2i(cx, 6), h).ok:
			cell = Vector2i(cx, 6)
			before = h
			print("uneven cell: ", factory.check_placement(Db.machine(&"smelter"), cell, h).reason)
			break
	GameState.add_item(&"rock", 300)
	var lvl := roundi(before if before != null else 0.0)
	var g2 := Digging.grade(factory.voxel_tool, cell * 2, cell * 2 + Vector2i(2, 2), lvl, 300)
	await get_tree().create_timer(1.0).timeout
	GameState.add_item(&"ferrite_ore", 20); GameState.add_item(&"malachite_ore", 10)
	var chk := factory.check_placement(Db.machine(&"smelter"), cell, float(lvl))
	print("graded cell at %s from %s to %d: %s, placement %s" % [cell, before, lvl, g2, chk])
	if not chk.ok:
		print("FAIL: graded cell is not buildable")
		ok = false
	# 3. Build the demo factory and let it run.
	GameState.add_item(&"ferrite_plate", 10)
	build_demo()
	var pad: Machine = factory.machine_at(PAD_ORIGIN)
	pad.interact()
	print("loaded by hand, delivery progress %.2f" % GameState.delivery_progress())
	await get_tree().create_timer(10.0).timeout
	print("tier after launch: ", GameState.tier)
	if GameState.tier != 1:
		print("FAIL: delivery did not launch")
		ok = false
	await get_tree().create_timer(30.0).timeout
	for m in factory.machines:
		print("  %s at %s: %s" % [m.def.id, m.cell, m.describe().replace("\n", " | ")])
	var drill: DrillRig
	for m in factory.machines:
		if m is DrillRig:
			drill = m
	print("drill mined %d voxels, travelled %.1f m" % [drill.mined_total, drill.travelled])
	print("delivered toward tier 2: ", GameState.delivered)
	print("terrain consumed: %.0f" % GameState.terrain_consumed)
	if drill.mined_total == 0:
		print("FAIL: drill mined nothing")
		ok = false
	print("AUTOTEST ", "PASSED" if ok else "FAILED")
	get_tree().quit(0 if ok else 1)
