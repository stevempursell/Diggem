extends Node3D
## Starts the game: title screen, then builds the world in code (sky, day and
## night, storms, terrain, the lander, the first launch pad, the player, the
## HUD), loads or starts a save, and handles pause, autosave and quitting.
##
## Command-line options (after `--`). Any of them skip the title screen; the
## test ones use a throwaway world that is never saved:
##   --play             skip the title and start a new saved game
##   --continue         skip the title and continue the saved game
##   --shot=PATH        save a screenshot after --wait seconds, then quit
##   --wait=SECONDS     how long to wait before the screenshot (default 4)
##   --cam=x,y,z,yaw,pitch   start the player here (degrees)
##   --demo             build a small working factory next to the landing site
##   --storm            start in a full ion storm
##   --time=T           time of day, 0..1 (0.2 is mid-morning, 0.62 dusk, 0.8 night)
##   --tool=N           start holding tool N (1-3)
##   --run=SECONDS      let the factory run this long before the screenshot
##   --nohud            hide the HUD (for title art)
##   --title            show the title screen in a screenshot
##   --buildfx=SEC      restart every machine's build-in effect, shoot SEC seconds in
##   --drillspeed=N     multiply the hand drill's dig rate for this run (dev);
##                      [dev] drill_speed in user://settings.cfg sets it for good
##   --clipat=x,y,z,yaw,pitch  where the --clip drilling happens
##   --clipaim=x,y,z    with --clipat, aim the drill at this point
##   --clip             play a short scripted drilling and building sequence, then quit
##                      (record it with Godot's --write-movie out.avi --fixed-fps 30)
##   --scan             send a scanner ping as soon as the world is ready
##   --eject=ore|pod    drop ejecta 30 m in front of the camera, landing in 3 s
##   --quake            set off a tidal quake as soon as the world is ready
##   --wreck            place the last crew's wrecked cargo pod, as a new game does
##   --tier=N           start at containment tier N, with its field request already open
##   --launch=SEC       load the pad with the delivery after SEC seconds, so it launches
##   --showcase         place one of every machine in a row, east of the pad
##   --fps=SECONDS      log the frame rate every 5 s for this long, then quit
##   --looptest         headless: ore by depth, rock hardness, drill orders, every order to tier 5, storms, Shearite
##   --frametest        headless: frames on a rock face, a line that climbs them, digging around them
##   --padtest          headless: drive look, drill, tools and building with simulated controller input
##   --uitest           headless: title, new game, pause, quit to title, continue
##   --autotest         headless check of digging and the factory; prints results
##   --savetest=write|check   headless save round trip in its own slot (run write, then check)
## Keys: Esc pause, F5 quicksave, F1 controls.
## Debug keys: F8 ejecta, F9 demo factory, F10 next storm phase, F11 free ore, F12 tidal quake.

const LANDER_POS := Vector3(-9, 0, -3)
const PAD_ORIGIN := Vector2i(1, -5)
const AUTOSAVE_SECONDS := 120.0

var terrain: VoxelTerrain
var factory: Factory
var player: Player
var hud: Hud
var sky: SkyRig
var hazards: Hazards
var clock: DayCycle
var objectives: Objectives
var quakes: Quakes
var ejecta: Ejecta
var menus: Menus
var viewer: VoxelViewer
var _args := {}
var _ready_done := false
var _demo_built := false
var _saving := false
var _loading := false
var _save_enabled := false
var _pending_load := {}
var _mode := ""
var _autosave_left := AUTOSAVE_SECONDS
static var uitest_stage := 0
var _fps_timer := 0.0
var _fps_total := 0.0
var _fps_samples: Array[float] = []


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		_args[kv[0]] = kv[1] if kv.size() > 1 else ""
	get_tree().set_auto_accept_quit(false)
	if _args.has("drillspeed"):
		Settings.drill_speed_override = float(_args.drillspeed)
	if _args.has("savetest"):
		SaveGame.slot = "savetest"
		_args[_args.savetest] = ""
		if _args.savetest == "write":
			_args["play"] = ""
		else:
			_args["continue"] = ""
	menus = Menus.new()
	add_child(menus)
	menus.new_game.connect(func(): _start("new"))
	menus.continue_game.connect(func(): _start("continue"))
	menus.resumed.connect(_resume)
	menus.save_requested.connect(save_now)
	menus.quit_to_title.connect(_quit_to_title)
	menus.quit_game.connect(_quit)

	if _args.has("uitest"):
		SaveGame.slot = "uitest"
		if uitest_stage == 0:
			SaveGame.wipe()
		menus.show_title()
		await get_tree().process_frame
		print("uitest stage %d: title open %s, save exists %s" % [uitest_stage, menus.is_open(), SaveGame.exists()])
		if uitest_stage == 0:
			menus.close(); menus.new_game.emit()
		else:
			menus.close(); menus.continue_game.emit()
		return
	if _args.has("title"):
		menus.show_title()
		if _args.has("shot"):
			_screenshot()
	elif _args.has("continue") and SaveGame.exists():
		_start("continue")
	elif _args.has("play"):
		_start("new")
	elif _args.has("autotest") or _args.has("padtest") or _args.has("frametest") or _args.has("looptest") or _args.has("shot") or _args.has("demo") or _args.has("cam") or _args.has("clip") or _args.has("digbench"):
		_start("memory")
	else:
		menus.show_title()


## mode: "new" (fresh saved game), "continue" (load the save) or "memory" (test world, never saved).
var _load_warning := ""


func _start(mode: String) -> void:
	_mode = mode
	GameState.reset()
	var stream: VoxelStream = null
	if mode == "new":
		SaveGame.wipe()
	if mode == "continue":
		_pending_load = SaveGame.read()
		if SaveGame.read_problem != "":
			push_warning(SaveGame.read_problem)
			_load_warning = SaveGame.read_problem
	if mode != "memory":
		stream = SaveGame.make_stream()
		_save_enabled = true

	sky = SkyRig.new()
	add_child(sky)
	hazards = Hazards.new()
	hazards.sky = sky
	# The clock runs before the storm so the storm blends from this frame's sky.
	clock = DayCycle.new()
	clock.sky = sky
	clock.hazards = hazards
	add_child(clock)
	add_child(hazards)
	if _args.has("time"):
		clock.t = float(_args.time)

	terrain = TerrainBuilder.build()
	if stream:
		terrain.stream = stream
	add_child(terrain)
	if Settings.get("scatter") != false:
		Scatter.build(terrain)
	factory = Factory.new()
	factory.name = "Factory"
	factory.clock = clock
	add_child(factory)
	factory.setup(terrain)
	factory.lander_pos = LANDER_POS

	_make_lander()

	player = Player.new()
	player.name = "Player"
	player.factory = factory
	player.vt = factory.voxel_tool
	player.hazards = hazards
	player.clock = clock
	player.lander_pos = LANDER_POS
	add_child(player)
	player.global_position = Vector3(0, 0.2, 7)
	player.look_at_angles(deg_to_rad(8), deg_to_rad(4))
	if not _pending_load.is_empty():
		var pd: Dictionary = _pending_load.get("player", {})
		var pos = pd.get("pos")
		if pos is Array and pos.size() == 3:
			player.global_position = Vector3(pos[0], pos[1], pos[2])
	# The viewer makes the terrain load and mesh around the player.
	viewer = VoxelViewer.new()
	viewer.view_distance = Settings.view_distance
	viewer.view_distance_vertical_ratio = 0.5
	player.add_child(viewer)
	Settings.changed.connect(func(): viewer.view_distance = Settings.view_distance)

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

	var scanner := Scanner.new()
	scanner.player = player
	scanner.vt = factory.voxel_tool
	add_child(scanner)
	player.scanner = scanner
	var crystals := OreCrystals.new()
	crystals.vt = factory.voxel_tool
	crystals.target = player
	add_child(crystals)

	var dust := Dust.new()
	dust.target = player
	dust.hazards = hazards
	dust.sky = sky
	add_child(dust)

	quakes = Quakes.new()
	quakes.player = player
	quakes.factory = factory
	quakes.hazards = hazards
	quakes.lander_pos = LANDER_POS
	add_child(quakes)

	ejecta = Ejecta.new()
	ejecta.player = player
	ejecta.factory = factory
	ejecta.lander_pos = LANDER_POS
	add_child(ejecta)
	player.ejecta = ejecta

	objectives = Objectives.new()
	objectives.factory = factory
	add_child(objectives)

	hud = Hud.new()
	hud.player = player
	hud.hazards = hazards
	hud.factory = factory
	hud.clock = clock
	hud.objectives = objectives
	hud.quakes = quakes
	hud.ejecta = ejecta
	hud.lander_pos = LANDER_POS
	add_child(hud)
	if _args.has("nohud"):
		hud.visible = false
		player.set_viewmodel_visible(false)
		# Signs over machines are HUD too, for clean title art.
		get_tree().node_added.connect(func(n: Node):
			if n is Label3D:
				n.set_deferred("visible", false)
				n.set_deferred("transparency", 1.0))
	GameState.tier_changed.connect(_on_tier)
	if not _args.has("autotest"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _make_lander() -> void:
	var lander: Node3D = (load("res://assets/models/lander.glb") as PackedScene).instantiate()
	lander.position = LANDER_POS
	lander.rotation.y = deg_to_rad(-30)
	add_child(lander)
	var body := StaticBody3D.new()
	body.collision_layer = Factory.MACHINE_LAYER
	body.set_meta("lander", true)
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


func _process(delta: float) -> void:
	if player == null:
		return
	if not _ready_done:
		var area := AABB(player.global_position - Vector3(12, 6, 12), Vector3(24, 12, 24))
		if terrain.is_area_meshed(area):
			_ready_done = true
			_on_world_ready()
		return
	if _args.has("fps"):
		_fps_log(delta)
	if _save_enabled and not get_tree().paused:
		_autosave_left -= delta
		if _autosave_left <= 0.0:
			save_now()


func _on_world_ready() -> void:
	if _pending_load.is_empty():
		# The lander came with one launch pad, set down on the flat landing site.
		factory.place(Db.machine(&"launch_pad"), PAD_ORIGIN, 0, 0.0)
		GameState.message.emit("F1 for controls.")
		GameState.radio.emit("Breaker, this is Lattice Control. You're planetside. Dig ore, smelt it, and put plate on that launch pad. That thing overhead isn't waiting.")
		# Test worlds leave the wreck out, so their drop counts stay their own.
		if _mode == "new" or _args.has("wreck"):
			ejecta.place_wreck()
			get_tree().create_timer(40.0).timeout.connect(func():
				GameState.radio.emit("One more thing, Breaker. The last crew's cargo pod is still lying %s of you, under that smoke. Fuel and a bigger pack, if you want the walk. It's on your compass." % ejecta._compass(Ejecta.WRECK_OFFSET)))
	else:
		_loading = true
		SaveGame.apply(self, _pending_load)
		_loading = false
		_pending_load = {}
		GameState.message.emit("Welcome back. Containment tier %d." % GameState.tier)
	if _args.has("demo"):
		build_demo()
	if _args.has("showcase"):
		var spots := [Vector2i(-4, 1), Vector2i(-2, 1), Vector2i(0, 1), Vector2i(2, 1), Vector2i(4, 1),
			Vector2i(-3, -1), Vector2i(-1, -1), Vector2i(3, -1), Vector2i(5, -1), Vector2i(-5, -1)]
		var i := 0
		for m in Db.machines:
			if m.id in [&"conveyor", &"launch_pad"] or i >= spots.size():
				continue
			factory.place(m, spots[i], 2, 0.0)
			i += 1
	player.frozen = false
	if _args.has("tier"):
		GameState.tier = int(_args.tier)
		GameState.max_suit_power = GameState.base_suit_power()
		var open := GameState.current_request()
		GameState._request_announced = open.id if open else &""
		GameState.add_item(&"cinderite_ore", 34)
	if _args.has("launch"):
		# Load the first pad with this tier's delivery a moment in, so it lifts off.
		var need := Db.tier_requirements(GameState.tier)
		for id in need:
			GameState.add_item(id, int(need[id]))
		get_tree().create_timer(float(_args.launch)).timeout.connect(func():
			factory.machine_in(PAD_ORIGIN).interact())
	if _args.has("eject"):
		var d := ejecta.launch(22.0, 3.0, _args.eject)
		if not d.is_empty():
			var g = ejecta._ground(d.pos)
			var at: Vector3 = d.pos
			at.y = (g if g != null else at.y) + 1.0
			var look := at - player.camera.global_position
			player.look_at_angles(atan2(-look.x, -look.z), atan2(look.y, Vector2(look.x, look.z).length()))
	if _args.has("scan"):
		player.scanner.ping()
	if _args.has("quake"):
		var at := quakes.quake()
		if _args.has("shot") and at != Vector3.INF:
			# Stand on the rim, looking down into it.
			var back := (player.global_position - at)
			back.y = 0
			back = back.normalized() * 11.0
			player.global_position = at + back + Vector3(0, 9, 0)
			var look := at - player.global_position
			player.look_at_angles(atan2(-look.x, -look.z), -0.62)
			player.frozen = true
	hud.hide_loading()
	if _load_warning != "":
		GameState.message.emit(_load_warning)
		_load_warning = ""
	if _save_enabled:
		save_now(true)
	if _args.has("uitest"):
		_uitest()
	elif _args.has("padtest"):
		_padtest()
	elif _args.has("frametest"):
		_frametest()
	elif _args.has("looptest"):
		_looptest()
	elif _args.has("savetest"):
		_savetest()
	elif _args.has("autotest"):
		_autotest()
	elif _args.has("shot"):
		_screenshot()
	elif _args.has("clip"):
		_clip()
	elif _args.has("digbench"):
		_digbench()


const TIER_RADIO := {
	1: "Cargo received. That's one more segment of the Lattice holding. You're launching now, which makes you loud: expect ion storms from here on. They ground the rocket and starve the solar. Get under rock when they come.",
	2: "Received. Your crust is starting to flex under the pull. Expect quakes. The fissures they open are worth a look.",
	3: "Received. The segment is holding. Next one needs titanium, and that means going deep. Get the better drill down there.",
	4: "Received. Bad news with the good: the hole has started throwing out Shearite, and the next contract needs it. It only comes down from the sky, so keep a road to the surface.",
}


func _on_tier(t: int) -> void:
	if _loading:
		return
	Sfx.play("tier", -2.0)
	GameState.radio.emit(TIER_RADIO.get(t, "Cargo received. Segment %d is holding. Strain is down. Keep it coming." % t))
	if _save_enabled:
		save_now()


## Writes the save. Quiet saves show no message.
func save_now(quiet := false) -> VoxelSaveCompletionTracker:
	if not _save_enabled or not _ready_done or _saving:
		return null
	_autosave_left = AUTOSAVE_SECONDS
	var tracker := SaveGame.write(self)
	if not quiet:
		hud.flash_saved()
	return tracker


func _pause() -> void:
	if not _ready_done or menus.is_open():
		return
	get_tree().paused = true
	menus.show_pause()


func _resume() -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _quit_to_title() -> void:
	await _save_and_wait()
	get_tree().paused = false
	get_tree().reload_current_scene()


func _quit() -> void:
	await _save_and_wait()
	get_tree().quit()


func _save_and_wait() -> void:
	var tracker := save_now(true)
	if tracker == null:
		return
	_saving = true
	var waited := 0
	while not tracker.is_complete() and waited < 300:
		await get_tree().process_frame
		waited += 1
	_saving = false


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_quit()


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
	var hop: Hopper = factory.machine_in(Vector2i(-2, 3))
	hop._store(&"ferrite_ore", 40)
	hop._store(&"malachite_ore", 20)
	place.call(&"smelter", Vector2i(0, 3), 1)
	(factory.machine_in(Vector2i(0, 3)) as Smelter).fuel = 80.0
	for id in [&"solar_array", &"drill_rig"]:
		if not GameState.orders_paid.has(id):
			GameState.orders_paid.append(id)
	place.call(&"solar_array", Vector2i(-1, 5), 0)
	place.call(&"solar_array", Vector2i(0, 5), 0)
	place.call(&"solar_array", Vector2i(-2, 5), 0)
	# Smelter -> fabricator -> launch pad. The fabricator presses iron into plate
	# and copper into wire, both of which the first delivery wants.
	place.call(&"conveyor", Vector2i(1, 3), 0)
	place.call(&"fabricator", Vector2i(1, 2), 0)
	for z in [1, 0, -1, -2, -3]:
		place.call(&"conveyor", Vector2i(1, z), 0)
	# A fed burner generator, and a smelter with ore but no fuel, to show both states.
	place.call(&"burner_generator", Vector2i(3, 3), 0)
	(factory.machine_in(Vector2i(3, 3)) as BurnerGenerator).fuel = 20
	place.call(&"smelter", Vector2i(3, 1), 0)
	for i in 6:
		factory.machine_in(Vector2i(3, 1)).accept(&"ferrite_ore", Vector3i(3, 0, 2))
	GameState.message.emit("Demo factory built.")


func _unhandled_input(event: InputEvent) -> void:
	if player == null:
		return
	if event.is_action_pressed("pause"):
		_pause()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("quicksave"):
		save_now()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_F9: build_demo()
			KEY_F10: hazards.advance()
			KEY_F12: quakes.quake()
			KEY_F8: ejecta.launch()
			KEY_F11:
				for id in [&"ferrite_ore", &"malachite_ore", &"cinderite_ore", &"lumenite_ore", &"rock"]:
					GameState.add_item(id, 50)


## Measures how fast erosion removes ground at a few strengths (dev tool).
func _digbench() -> void:
	await get_tree().create_timer(2.0).timeout
	var vt := factory.voxel_tool
	var i := 0
	for strength in [0.0025, 0.005, 0.01, 0.04]:
		var p := Vector3(10 + i * 6, 0, 12)
		i += 1
		var removed := 0.0
		var steps := 0
		var t0 := Time.get_ticks_usec()
		for k in 600:  # 30 s at 20 steps a second
			var hit := vt.raycast(p + Vector3(0, 6, 0), Vector3.DOWN, 40.0)
			if hit == null:
				print("  no hit at step %d" % k)
				break
			var at: Vector3 = Vector3(hit.position) + Vector3(0.5, -0.4, 0.5)
			Digging.erode(vt, at, 0.9, strength)
			if k == 599 or k == 0:
				print("  step %d hit %s" % [k, hit.position])
			removed += Digging.last_volume
			steps += 1
		var ms := (Time.get_ticks_usec() - t0) / 1000.0 / maxf(1, steps)
		print("strength %.4f: %.1f m3 in 30 s = %.1f m3/min, %.2f ms per step" % [strength, removed, removed * 2.0, ms])
	get_tree().quit()


## A scripted few seconds of hand drilling, then building, for a video clip.
func _clip() -> void:
	player.frozen = false
	player.set_viewmodel_visible(true)
	# --clipat=x,y,z,yaw,pitch moves the drilling part somewhere else.
	var at := [2.0, 0.3, 4.0, 200.0, -48.0]
	if _args.has("clipat"):
		var v: PackedStringArray = _args.clipat.split(",")
		for k in mini(v.size(), 5):
			at[k] = float(v[k])
	GameState.add_item(&"ferrite_ore", 200); GameState.add_item(&"malachite_ore", 100)
	GameState.add_item(&"rock", 60)
	if _args.has("clipat"):
		# Let the ground there load before standing on it.
		player.frozen = true
		player.global_position = Vector3(at[0], at[1] + 3.0, at[2])
		await get_tree().create_timer(2.5).timeout
		player.frozen = false
	player.global_position = Vector3(at[0], at[1], at[2])
	var yaw0: float = at[3]
	var pitch0: float = at[4]
	# --clipaim=x,y,z points the drill at a spot instead of yaw and pitch.
	if _args.has("clipaim"):
		await get_tree().create_timer(0.3).timeout
		var v: PackedStringArray = _args.clipaim.split(",")
		var d := Vector3(float(v[0]), float(v[1]), float(v[2])) - player.camera.global_position
		yaw0 = rad_to_deg(atan2(-d.x, -d.z))
		pitch0 = rad_to_deg(atan2(d.y, Vector2(d.x, d.z).length())) + 3.0
	player.look_at_angles(deg_to_rad(yaw0), deg_to_rad(pitch0))
	await get_tree().create_timer(1.5).timeout
	# Drill a short trench, sweeping slowly across.
	player.tool = Player.Tool.DRILL
	player.auto_fire = true
	var t := 0.0
	while t < 9.0:
		await get_tree().process_frame
		var dt := get_process_delta_time()
		t += dt
		# Hold on one spot and drift slowly, like a player boring in.
		player.look_at_angles(deg_to_rad(yaw0 + 4.0 * sin(t * 0.5)), deg_to_rad(pitch0 - t * 0.6))
	player.auto_fire = false
	await get_tree().create_timer(0.5).timeout
	# Build a little line on the flat ground: smelter, then belts toward it.
	player.tool = Player.Tool.BUILD
	var plan := [
		[&"smelter", 160.0, -24.0],
		[&"conveyor", 140.0, -30.0],
		[&"conveyor", 128.0, -33.0],
		[&"hopper", 115.0, -34.0],
	]
	yaw0 = 200.0
	for step in plan:
		player.build_index = Db.machines.find(Db.machine(step[0]))
		var from_yaw := yaw0
		var turn := 0.0
		while turn < 0.6:
			await get_tree().process_frame
			turn += get_process_delta_time()
			var k := smoothstep(0.0, 0.6, turn)
			player.look_at_angles(deg_to_rad(lerpf(from_yaw, step[1], k)), deg_to_rad(step[2]))
		yaw0 = step[1]
		await get_tree().create_timer(0.35).timeout
		player._try_place()
		await get_tree().create_timer(1.3).timeout
	await get_tree().create_timer(1.0).timeout
	get_tree().quit()


func _screenshot() -> void:
	if _args.has("pit"):
		# A wide stepped pit down to --pit metres below the landing site, to
		# look at what the deep rock holds. Camera on the rim, looking in.
		var depth := float(_args.pit)
		var c := Vector3(-70, 0, -40)
		for y in range(int(-depth), 30, 2):
			var r := 9.0 + (y + depth) * 0.35
			for x in range(int(-r), int(r) + 1, 2):
				for z in range(int(-r), int(r) + 1, 2):
					if x * x + z * z <= r * r:
						Digging.bite(factory.voxel_tool, c + Vector3(x, y, z), 2.7)
		player.frozen = true
		player.global_position = c + Vector3(0, -depth + 2, 0)
		await get_tree().create_timer(2.0).timeout
		var cam := Camera3D.new()
		cam.fov = 72.0
		add_child(cam)
		cam.global_position = c + Vector3(7, -depth + 7, 7)
		cam.look_at(c + Vector3(-6, -depth + 1, -6))
		cam.current = true
		player.visible = false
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
	if _args.has("burst"):
		# Fire dig bursts where the camera looks, to check the effect in a shot.
		var cam := player.camera
		var q := PhysicsRayQueryParameters3D.create(cam.global_position, cam.global_position - cam.global_basis.z * 20.0, 1)
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if hit:
			for i in 3:
				Effects.dig_burst(self, hit.position, hit.normal, Db.item_color(&"rock"))
				await get_tree().create_timer(0.12).timeout
			await get_tree().create_timer(0.2).timeout
	if _args.has("buildfx"):
		# Restart every machine's build-in and catch it part way.
		for m in factory.views:
			factory.views[m].play_build()
		await get_tree().create_timer(float(_args.buildfx)).timeout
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
	var first := GameState.current_requirements()
	for id in first:
		GameState.add_item(id, first[id])
	build_demo()
	# 3a. The burner phase: a smelter does nothing without cinderite, and a
	# burner generator only makes power once it is fed.
	factory.place(Db.machine(&"smelter"), Vector2i(6, 8), 1, 0.0)
	factory.place(Db.machine(&"burner_generator"), Vector2i(8, 8), 1, 0.0)
	var cold: Smelter = factory.machine_in(Vector2i(6, 8))
	var burner: BurnerGenerator = factory.machine_in(Vector2i(8, 8))
	for i in 4:
		cold.accept(&"ferrite_ore", Vector3i(6, 0, 9))
	await get_tree().create_timer(1.5).timeout
	if cold.recipe != null or burner.power_supply() > 0.0:
		print("FAIL: smelter or burner ran without fuel"); ok = false
	cold.accept(&"cinderite_ore", Vector3i(6, 0, 9))
	burner.accept(&"cinderite_ore", Vector3i(8, 0, 9))
	await get_tree().create_timer(1.5).timeout
	print("burner phase: smelter '%s', burner %.0f kW" % [cold.status, burner.power_supply()])
	if cold.recipe == null or burner.power_supply() <= 0.0:
		print("FAIL: smelter or burner did not run on cinderite"); ok = false
	var pad: Machine = factory.machine_in(PAD_ORIGIN)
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
	var fab: Fabricator
	for m in factory.machines:
		if m is Fabricator:
			fab = m
	print("fabricator made %d parts" % GameState.stats.get("parts_made", 0))
	if GameState.stats.get("parts_made", 0) == 0:
		print("FAIL: fabricator made nothing")
		ok = false
	# 3b. Work orders: locked until paid, at the lander only.
	var drill_def := Db.machine(&"drill_rig")
	GameState.orders_paid.erase(&"drill_rig")
	var locked := not GameState.is_unlocked(drill_def)
	GameState.add_item(&"ferrite_plate", 20); GameState.add_item(&"iron_rod", 20); GameState.add_item(&"copper_wire", 12)
	print("work order: ", GameState.pay_order(drill_def))
	if not locked or not GameState.is_unlocked(drill_def) or GameState.count(&"iron_rod") != 0:
		print("FAIL: work order")
		ok = false
	# 3c. Fabricator switches iron between plate and rod.
	var fab2: Fabricator = factory.place(Db.machine(&"fabricator"), Vector2i(8, 7), 1, 0.0)
	print(fab2.alt_interact())
	GameState.add_item(&"iron_ingot", 4)
	fab2.interact()
	# 4. Assembler: hand-load parts and check a field brace and a relay unit come out.
	GameState.tier = 3
	var asm_def := Db.machine(&"assembler")
	GameState.orders_paid.append(&"assembler")
	var asm: Assembler = factory.place(asm_def, Vector2i(4, 7), 1, 0.0)
	GameState.add_item(&"ferrite_plate", 2); GameState.add_item(&"iron_rod", 2)
	GameState.add_item(&"copper_wire", 4); GameState.add_item(&"lumen_cell", 1)
	asm.interact()
	await get_tree().create_timer(8.5).timeout
	# Pin it to relay units, so the brace it just made goes back in.
	while asm.pinned == null or asm.pinned.id != &"relay_unit":
		asm.alt_interact()
	asm.interact()
	await get_tree().create_timer(9.0).timeout
	print("assembler: ", asm.describe().replace("\n", " | "))
	print("fabricator 2: ", fab2.describe().replace("\n", " | "))
	if GameState.stats.get("assembled", 0) < 2:
		print("FAIL: assembler made %d parts, wanted a brace and a relay unit" % GameState.stats.get("assembled", 0))
		ok = false
	if not fab2.outputs.has(&"iron_rod"):
		print("FAIL: fabricator did not make rod")
		ok = false
	# 5. Sorter and splitter: feed mixed ore in at the back, count what comes out each side.
	var hop := Db.machine(&"hopper")
	var sorter: Sorter = factory.place(Db.machine(&"sorter"), Vector2i(6, 9), 1, 0.0)
	var outs := {}
	for c in [Vector2i(7, 9), Vector2i(6, 8), Vector2i(6, 10)]:
		outs[c] = factory.place(hop, c, 0, 0.0)
	var splitter: Splitter = factory.place(Db.machine(&"splitter"), Vector2i(-6, 9), 1, 0.0)
	var souts := {}
	for c in [Vector2i(-5, 9), Vector2i(-6, 8), Vector2i(-6, 10)]:
		souts[c] = factory.place(hop, c, 0, 0.0)
	for i in 8:
		var it := &"ferrite_ore" if i % 2 == 0 else &"malachite_ore"
		while not sorter.accept(it, Vector3i(5, 0, 9)):
			await get_tree().physics_frame
	for i in 6:
		while not splitter.accept(&"rock", Vector3i(-7, 0, 9)):
			await get_tree().physics_frame
	await get_tree().create_timer(1.5).timeout
	var front: Hopper = outs[Vector2i(7, 9)]
	var sides: int = outs[Vector2i(6, 8)].contents.get(&"malachite_ore", 0) + outs[Vector2i(6, 10)].contents.get(&"malachite_ore", 0)
	print("sorter: front %s, sides %d malachite" % [front.contents, sides])
	var counts := []
	for c in souts:
		counts.append(souts[c].contents.get(&"rock", 0))
	print("splitter outputs: ", counts)
	if front.contents.get(&"ferrite_ore", 0) != 4 or front.contents.has(&"malachite_ore") or sides != 4:
		print("FAIL: sorter misrouted")
		ok = false
	if counts != [2, 2, 2]:
		print("FAIL: splitter uneven")
		ok = false
	# 9. Ejecta: an ore fall lands, gets dug out and disappears; a supply pod gives parts.
	var ore := ejecta.launch(20.0, 0.2, "ore")
	var pod := ejecta.launch(26.0, 0.2, "pod")
	# launch() gives {} when it finds no clear ground; try a little further out.
	var tries := 0
	while (ore.is_empty() or pod.is_empty()) and tries < 6:
		tries += 1
		if ore.is_empty():
			ore = ejecta.launch(20.0 + tries * 6.0, 0.2, "ore")
		if pod.is_empty():
			pod = ejecta.launch(26.0 + tries * 6.0, 0.2, "pod")
	await get_tree().create_timer(1.5).timeout
	var dug_ej := 0
	while ejecta.drops.has(ore) and dug_ej < 5000:
		dug_ej += ejecta.mine(ore, 60)[StringName(ore.item)]
	var opened := ejecta.interact(pod)
	print("ejecta: ore fall gave %d of %d, pod: %s" % [dug_ej, ore.total, opened])
	if dug_ej != ore.total or ejecta.drops.has(ore) or ejecta.drops.has(pod) or not ore.has("node"):
		print("FAIL: ejecta")
		ok = false
	# 9b. A field request takes its items from the pack and pays its reward.
	var freq := GameState.current_request()
	if GameState.tier >= 1 and freq:
		var pack_before := GameState.pack_capacity()
		var suit_before := GameState.max_suit_power
		var drill_before := GameState.drill_multiplier()
		var short := GameState.hand_in_request()
		for id in freq.items:
			GameState.add_item(id, int(freq.items[id]))
		var said := GameState.hand_in_request()
		var paid := GameState.pack_capacity() > pack_before or GameState.max_suit_power > suit_before or GameState.drill_multiplier() > drill_before
		print("request %s: %s / %s" % [freq.id, short, said])
		if not short.begins_with("Request needs") or not GameState.requests_done.has(freq.id) or not paid:
			print("FAIL: field request")
			ok = false
	else:
		print("FAIL: no field request open at tier ", GameState.tier)
		ok = false
	# 9a. The wrecked pod pays out fuel and pack space, once.
	var wreck := ejecta.place_wreck()
	var fuel_before := GameState.count(&"cinderite_ore")
	var bonus_before := GameState.pack_bonus
	ejecta.interact(wreck)
	if GameState.count(&"cinderite_ore") <= fuel_before or GameState.pack_bonus != bonus_before + 50 or ejecta.drops.has(wreck):
		print("FAIL: wrecked pod")
		ok = false
	# 10. Digging may not undermine a machine or the lander; far terrain is not bored blind.
	var pad_m := factory.machine_in(PAD_ORIGIN)
	var under_pad := Digging.bite(factory.voxel_tool, pad_m.center() + Vector3(0, -1.5, 0), 1.6)
	var under_lander := Digging.bite(factory.voxel_tool, LANDER_POS + Vector3(0, -1.0, 0), 1.6)
	var blocked := Digging.last_status == Digging.BLOCKED and under_pad.is_empty() and under_lander.is_empty()
	Digging.bite(factory.voxel_tool, Vector3(5000, 0, 5000), 1.6)
	var unloaded := Digging.last_status == Digging.UNLOADED
	print("guard: blocked under pad and lander %s, far terrain unloaded %s" % [blocked, unloaded])
	if not blocked or not unloaded:
		print("FAIL: dig guard")
		ok = false
	# 10a. Picking up from a belt line takes everything riding it.
	var a_belt: Conveyor = null
	for m in factory.machines:
		if m is Conveyor:
			if a_belt == null:
				a_belt = m
			if m.item == &"":
				m.item = &"ferrite_ore"
	var space_before := GameState.pack_space()
	print("belt pickup: ", a_belt.interact())
	if GameState.pack_space() >= space_before:
		print("FAIL: picking up from a belt took nothing")
		ok = false
	# 10b. A rig keeps digging while the player is far beyond draw distance.
	var home := player.global_position
	player.frozen = true
	player.global_position = Vector3(3000, 80, 3000)
	await get_tree().create_timer(6.0).timeout
	var mined_before := drill.mined_total
	drill.travelled = 0.0
	drill.buffer.clear()
	drill._timer = 0.0
	await get_tree().create_timer(3.0).timeout
	print("rig while away: %s, mined %d -> %d" % [drill.status, mined_before, drill.mined_total])
	if drill.status.begins_with("Waiting for the ground") or (drill.mined_total == mined_before and drill.travelled == 0.0):
		print("FAIL: rig stopped when the player left")
		ok = false
	player.global_position = home
	player.frozen = false
	await get_tree().create_timer(2.0).timeout
	# 11. Two pads, one delivery: only one tier goes up.
	var pad2 := factory.place(Db.machine(&"launch_pad"), PAD_ORIGIN + Vector2i(4, 0), 0, 0.0)
	var tier_before := GameState.tier
	var strain_before := GameState.strain
	# Split the contract over both rockets (each under its cap), so both fly together.
	var req := GameState.current_requirements()
	var flip := false
	for id in req:
		for i in req[id] - GameState.delivered.get(id, 0):
			var into: LaunchPad = pad2 if flip and pad2.cargo < LaunchPad.CARGO_CAP - 1 else pad_m
			if into.cargo >= LaunchPad.CARGO_CAP - 1:
				into = pad2
			into.accept(id, Vector3i.ZERO)
			flip = not flip
	print("two pads: cargo %d and %d, states %d %d" % [pad_m.cargo, pad2.cargo, pad_m.state, pad2.state])
	await get_tree().create_timer(LaunchPad.LAUNCH_SECONDS + 1.0).timeout
	print("two pads: tier %d -> %d, strain %.0f -> %.0f" % [tier_before, GameState.tier, strain_before, GameState.strain])
	if GameState.tier != tier_before + 1:
		print("FAIL: two pads launched one delivery twice")
		ok = false
	var junk := pad2.accept(&"rock", Vector3i.ZERO)
	if not junk or pad2.held_items().get(&"rock", 0) != 1:
		print("FAIL: pad jams on unneeded goods")
		ok = false
	print("AUTOTEST ", "PASSED" if ok else "FAILED")
	get_tree().quit(0 if ok else 1)


const SAVETEST_HOLE := Vector3(6, -1.0, 14)


func _savetest() -> void:
	await get_tree().physics_frame
	if _args.has("write"):
		Digging.bite(factory.voxel_tool, SAVETEST_HOLE, 2.0)
		GameState.add_item(&"ferrite_ore", 50)
		GameState.add_item(&"malachite_ore", 20)
		GameState.add_item(&"rock", 40)
		GameState.add_item(&"cinderite_ore", 5)
		factory.place(Db.machine(&"smelter"), Vector2i(3, 3), 1, 0.0)
		factory.machine_in(Vector2i(3, 3)).interact()
		# Two frames up in the air with a belt carrying up through them.
		factory.frames.place(Vector3i(6, 4, 6))
		factory.frames.place(Vector3i(6, 5, 6))
		factory.place(Db.machine(&"conveyor"), Vector2i(6, 6), Machine.UP, 8.0)
		clock.t = 0.55
		var drop := ejecta.launch(300.0, 999.0, "ore")
		drop.units = 77
		GameState.strain = 42.0
		GameState.requests_done.append(&"boiler_fuel")
		GameState.drill_bonus = 0.25
		player.global_position = Vector3(4, 0.5, 9)
		print("savetest wrote: inventory %s, machines %d, hole %.2f" % [GameState.inventory, factory.machines.size(),
			factory.voxel_tool.get_voxel_f(SAVETEST_HOLE)])
		await _save_and_wait()
		get_tree().quit()
		return
	var ok := true
	var hole := factory.voxel_tool.get_voxel_f(SAVETEST_HOLE)
	var sm: Machine = factory.machine_in(Vector2i(3, 3))
	print("savetest read: inventory %s, machines %d, hole %.2f, clock %.2f, player %s" % [GameState.inventory,
		factory.machines.size(), hole, clock.t, player.global_position])
	if hole < 0.0:
		print("FAIL: dug hole came back solid"); ok = false
	if not sm is Smelter:
		print("FAIL: smelter missing"); ok = false
	var up := factory.machine_at(Vector3i(6, 4, 6), true)
	if factory.frames.slots.size() != 2 or not up is Conveyor or up.dir != Machine.UP or not factory.frames.holds(up):
		print("FAIL: frames or the belt on them not restored: ", factory.frames.slots.keys()); ok = false
	else:
		print("  smelter: ", sm.describe().replace("\n", " | "))
	# A new game's wrecked pod and the ore fall the write step launched.
	var ore_falls := ejecta.drops.filter(func(d): return d.kind == "ore")
	var wrecks := ejecta.drops.filter(func(d): return d.get("wreck", false))
	if ejecta.drops.size() != 2 or ore_falls.size() != 1 or wrecks.size() != 1 or ore_falls[0].units != 77 or ore_falls[0].landed or not wrecks[0].landed:
		print("FAIL: ejecta not restored: ", ejecta.drops); ok = false
	if GameState.count(&"rock") != 40 or absf(clock.t - 0.55) > 0.01 or absf(GameState.strain - 42.0) > 0.5:
		print("FAIL: game state not restored"); ok = false
	if not GameState.requests_done.has(&"boiler_fuel") or absf(GameState.drill_multiplier() - 1.25) > 0.001:
		print("FAIL: field requests not restored"); ok = false
	print("SAVETEST ", "PASSED" if ok else "FAILED")
	get_tree().quit(0 if ok else 1)


func _fps_log(delta: float) -> void:
	_fps_timer += delta
	_fps_total += delta
	# Walk the camera in a slow circle so terrain keeps streaming in.
	player.rotation.y += delta * 0.4
	if _fps_timer >= 5.0:
		_fps_timer = 0.0
		var fps := Engine.get_frames_per_second()
		_fps_samples.append(fps)
		print("fps %d  draw calls %d  prims %dk  vram %d MB" % [fps,
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000,
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576])
	if _fps_total >= float(_args.fps):
		var lo: float = _fps_samples.min() if _fps_samples else 0.0
		print("FPS min %d avg %d on %s" % [lo, _fps_samples.reduce(func(a, b): return a + b, 0.0) / maxf(1, _fps_samples.size()),
			RenderingServer.get_video_adapter_name()])
		get_tree().quit()


## Producers of every item: item -> [{inputs, out, via}]. Ores come from
## geology (with the drill hardness they need) or, for Shearite, from the sky.
func _producers() -> Dictionary:
	var by := {}
	var add := func(out_id: StringName, inputs: Dictionary, n: int, via: String):
		if not by.has(out_id):
			by[out_id] = []
		by[out_id].append({"inputs": inputs, "out": n, "via": via})
	for r in Db.recipes.values():
		add.call(r.output_id, {r.input_id: r.input_count}, r.output_count, "smelter")
	for r in Db.fabrications:
		add.call(r.output_id, {r.input_id: r.input_count}, r.output_count, "fabricator")
	for a in Db.assemblies:
		add.call(a.output_id, a.inputs, a.output_count, "assembler")
	return by


## Can `id` be made with a drill of `hard` at containment `tier`? Fills `raw`
## with ore per item made.
func _makeable(id: StringName, hard: int, tier: int, by: Dictionary, raw: Dictionary, n := 1.0) -> bool:
	for o in Db.ores:
		if o.item_id == id:
			var need := maxi(o.hardness, Geology.rock_hardness(minf(o.max_y, 0.0)))
			raw[id] = raw.get(id, 0.0) + n
			return need <= hard
	if id == &"shearite_ore":
		raw[id] = raw.get(id, 0.0) + n
		return tier >= Ejecta.SHEARITE_TIER
	for p in by.get(id, []):
		var ok := true
		var sub := {}
		for k in p.inputs:
			if not _makeable(k, hard, tier, by, sub, n * p.inputs[k] / float(p.out)):
				ok = false
				break
		if ok:
			for k in sub:
				raw[k] = raw.get(k, 0.0) + sub[k]
			return true
	return false


func _looptest() -> void:
	await get_tree().physics_frame
	await get_tree().create_timer(0.5).timeout
	var ok := true
	# 1. Ore by depth: thin near the top, richer deep; new ores only deep.
	var count_ores := func(y0: float, y1: float) -> Dictionary:
		var c := {}
		for x in range(-60, 61, 3):
			for z in range(-60, 61, 3):
				for y in range(int(y1), int(y0) + 1, 2):
					var id := Geology.material_at(Vector3(x, y, z))
					c[id] = c.get(id, 0) + 1
		return c
	var top: Dictionary = count_ores.call(-1.0, -9.0)
	var deep: Dictionary = count_ores.call(-46.0, -54.0)
	print("ore near the surface: ", top)
	print("ore 46-54 m down:     ", deep)
	for id in [&"ferrite_ore", &"malachite_ore"]:
		if deep.get(id, 0) < top.get(id, 0) * 1.5:
			print("FAIL: %s is not richer deep" % id); ok = false
	for id in [&"quartz_ore", &"titanite_ore", &"shearite_ore"]:
		if top.get(id, 0) > 0:
			print("FAIL: %s near the surface" % id); ok = false
	if deep.get(&"quartz_ore", 0) == 0 or deep.get(&"titanite_ore", 0) == 0 or deep.get(&"shearite_ore", 0) > 0:
		print("FAIL: quartz and titanite should be deep, Shearite never in the rock"); ok = false
	# 2. Hardness and drills: the Mk1 can't go below 16 m; each order goes deeper.
	GameState.reset()
	var hard_at := [Geology.rock_hardness(-5.0), Geology.rock_hardness(-20.0), Geology.rock_hardness(-50.0), Geology.rock_hardness(-80.0)]
	print("rock hardness at 5/20/50/80 m: ", hard_at, "  drill: ", GameState.hand_tool().display_name)
	if hard_at != [1, 2, 3, 4] or GameState.hand_tool().hardness != 1:
		print("FAIL: hardness bands or starting drill"); ok = false
	GameState.add_item(&"ferrite_plate", 30); GameState.add_item(&"iron_rod", 20); GameState.add_item(&"copper_wire", 30)
	var early := GameState.order_drill()
	GameState.tier = 1
	var paid := GameState.order_drill()
	print("Mk2 at tier 0: ", early, "\nMk2 at tier 1: ", paid)
	if GameState.hand_tool().hardness != 2 or GameState.count(&"iron_rod") != 0:
		print("FAIL: Mk2 drill order"); ok = false
	# 3. Every order to tier 5 can be made with the drill the factory could have
	# by then, and needs more kinds of ore and more ore per item as it goes.
	var by := _producers()
	var last_kinds := 0
	for t in 5:
		var hard := 1
		for d in Db.hand_tools:
			var sub := {}
			var parts_ok := true
			for k in d.work_order:
				parts_ok = parts_ok and _makeable(k, hard, t, by, sub)
			if d.unlock_tier <= t and parts_ok:
				hard = maxi(hard, d.hardness)
		var raw := {}
		var all_ok := true
		var req := Db.tier_requirements(t)
		var items := 0
		for id in req:
			items += req[id]
			if not _makeable(id, hard, t, by, raw, req[id]):
				print("FAIL: order %d needs %s, which can't be made with a hardness %d drill" % [t + 1, id, hard]); ok = false
				all_ok = false
		var total := 0.0
		for k in raw:
			total += raw[k]
		var kinds := raw.keys().filter(func(k): return k != &"cinderite_ore").size()
		print("order %d (worked at tier %d, drill hardness %d): %s\n   raw ore %s = %.0f, %.1f per item" % [
			t + 1, t, hard, req, raw, total, total / items])
		if kinds < last_kinds:
			print("FAIL: order %d needs fewer kinds of ore than the one before" % (t + 1)); ok = false
		last_kinds = kinds
	if not Db.tier_requirements(4).has(&"field_emitter"):
		print("FAIL: the order worked at tier 4 should need Shearite parts"); ok = false
	# 4. Launch every order through the pad, holding through a storm once.
	GameState.reset()
	var pad: LaunchPad = factory.machine_in(PAD_ORIGIN)
	for t in 5:
		var req := GameState.current_requirements()
		for id in req:
			for i in req[id]:
				pad.accept(id, Vector3i.ZERO)
		if t == 1:
			hazards.phase = Hazards.Phase.STORM
			pad.tick(1.0)
			pad.tick(1.0)
			print("storm: pad '%s'" % pad.status)
			if pad.state != LaunchPad.State.LOADING:
				print("FAIL: rocket launched in an ion storm"); ok = false
			hazards.phase = Hazards.Phase.CALM
		for i in 4:
			pad.tick(LaunchPad.LAUNCH_SECONDS + 0.1)
		if GameState.tier != t + 1:
			print("FAIL: order %d did not raise the tier (tier %d, pad %s)" % [t + 1, GameState.tier, pad.status]); ok = false
	print("tier after five orders: ", GameState.tier)
	# 5. Shearite only falls from tier 4.
	GameState.tier = 3
	var seen := {}
	for i in 30:
		var d := ejecta.launch(300.0, 999.0, "ore")
		if d:
			seen[d.item] = true
	GameState.tier = 4
	var sh := ejecta.launch(300.0, 999.0, "shearite")
	print("ore falls at tier 3: ", seen.keys(), "  forced at tier 4: ", sh.get("item"), " x", sh.get("units"))
	if seen.has("shearite_ore") or sh.get("item") != "shearite_ore":
		print("FAIL: Shearite falls"); ok = false
	# 6. The new parts come out of the assembler.
	GameState.orders_paid.append(&"assembler")
	var asm: Assembler = factory.place(Db.machine(&"assembler"), Vector2i(4, 7), 1, 0.0)
	var gen: BurnerGenerator = factory.place(Db.machine(&"burner_generator"), Vector2i(6, 7), 1, 0.0)
	for i in 30:
		gen.accept(&"cinderite_ore", Vector3i(6, 0, 8))
	GameState.add_item(&"quartz_glass", 2); GameState.add_item(&"copper_wire", 4); GameState.add_item(&"ferrite_plate", 2)
	GameState.add_item(&"titanium_plate", 4); GameState.add_item(&"field_brace", 2); GameState.add_item(&"shearite_crystal", 1)
	var made := {}
	for round in 6:
		asm.interact()
		await get_tree().create_timer(12.0).timeout
		for id in asm.outputs:
			made[id] = made.get(id, 0) + asm.outputs[id]
	asm.interact()
	await get_tree().create_timer(12.0).timeout
	asm.interact()
	print("assembler made (cumulative views): ", made, "  pack: circuit %d strut %d emitter %d" % [
		GameState.count(&"circuit"), GameState.count(&"alloy_strut"), GameState.count(&"field_emitter")])
	if GameState.count(&"field_emitter") < 1:
		print("FAIL: no field emitter from the assembler"); ok = false
	print("LOOPTEST ", "PASSED" if ok else "FAILED")
	get_tree().quit(0 if ok else 1)


## Builds a short line up a cut rock face on frames: ore rides a belt up into
## a smelter, whose ingots ride another belt up to a hopper two layers higher.
## Then digs the rock out from behind the frames and checks nothing moved.
func _frametest() -> void:
	await get_tree().physics_frame
	await get_tree().create_timer(1.0).timeout
	var ok := true
	var fr := factory.frames
	# A wall: carve a pit so there is a vertical face at x = 40.
	var gy = factory.ground_height(41.0, 41.0, 40.0)
	for probe in [70.0, 30.0, 0.0, -20.0]:
		if gy == null:
			gy = factory.ground_height(41.0, 41.0, probe)
	if gy == null:
		print("FRAMETEST FAILED: no ground"); get_tree().quit(1); return
	var top := Machine.level_of(gy)
	var carved := {}
	for y in range(top - 5, top + 1):
		for x in range(42, 50, 2):
			for z in range(36, 48, 2):
				Digging.bite(factory.voxel_tool, Vector3(x, y * 2 + 1, z), 1.95)
				carved[Digging.last_status] = carved.get(Digging.last_status, 0) + 1
	print("pit carve statuses ", carved)
	await get_tree().create_timer(0.5).timeout
	var b := top - 5
	var col := Vector3i(20, b, 20)   # x 40..42: clipping into the face
	print("frame slot ", col, " check ", fr.can_place(col))
	var floating := fr.can_place(Vector3i(24, top + 3, 20))
	print("frame in open air: ", floating)
	ok = ok and fr.can_place(col).ok and not floating.ok
	# Frames: a column of four up the face, and one beside the second layer.
	for i in 4:
		fr.place(col + Vector3i(0, i, 0))
	fr.place(col + Vector3i(0, 1, 1))
	fr.place(col + Vector3i(0, 2, 1))
	var belt_def := Db.machine(&"conveyor")
	var up1 := factory.place(belt_def, Vector2i(col.x, col.z), Machine.UP, b * 2.0)
	var sm: Smelter = factory.place(Db.machine(&"smelter"), Vector2i(col.x, col.z), 2, (b + 1) * 2.0)
	var up2 := factory.place(belt_def, Vector2i(col.x, col.z + 1), Machine.UP, (b + 1) * 2.0)
	var hop: Hopper = factory.place(Db.machine(&"hopper"), Vector2i(col.x, col.z + 1), 0, (b + 2) * 2.0)
	print("in frames: belt %s smelter %s, mount check on a free frame: %s" % [fr.holds(up1), fr.holds(sm),
		factory.check_in_frame(Db.machine(&"smelter"), col + Vector3i(0, 3, 0), 0)])
	sm.fuel = 50.0
	var fed := 0
	var t := 0.0
	while t < 40.0:
		if fed < 6 and up1.accept(&"ferrite_ore", up1.back_cell()):
			fed += 1
		await get_tree().create_timer(0.25).timeout
		t += 0.25
		if hop.held_items().get(&"iron_ingot", 0) >= 6:
			break
	print("fed %d ore up the wall, hopper two layers up holds %s" % [fed, hop.held_items()])
	ok = ok and hop.held_items().get(&"iron_ingot", 0) >= 6
	# Dig the rock out from behind and under the frames: they stay put.
	var before := sm.base_y
	for y in range(b - 1, b + 4):
		for z in range(38, 46, 2):
			Digging.bite(factory.voxel_tool, Vector3(38.5, y * 2 + 1, z), 1.8)
			Digging.bite(factory.voxel_tool, Vector3(36.5, y * 2 + 1, z), 1.8)
	await get_tree().create_timer(0.5).timeout
	print("dug behind the frames: status %d, smelter still at %.1f, frames %d" % [Digging.last_status, sm.base_y, fr.slots.size()])
	ok = ok and Digging.last_status == Digging.OK and sm.base_y == before and fr.slots.size() == 6
	if not ok:
		print("FAIL: frames moved or digging was blocked")
	if _args.has("shot"):
		# Stand in the pit looking back at the frame column.
		var look := Frames.slot_origin(col) + Vector3(0, 3.5, 1.5)
		var cam := Camera3D.new()
		cam.fov = 70.0
		add_child(cam)
		cam.global_position = look + Vector3(5.5, 0.5, 3.5)
		cam.look_at(look)
		cam.current = true
		player.visible = false
		_screenshot()
		return
	# The build tool: aim at the rock face to place a frame, then at that
	# frame to mount a belt turned to carry up.
	var fi := -1
	var bi := -1
	for i in Db.machines.size():
		if Db.machines[i].id == &"frame": fi = i
		if Db.machines[i].id == &"conveyor": bi = i
	GameState.add_item(&"iron_rod", 10); GameState.add_item(&"ferrite_plate", 10)
	GameState.add_item(&"ferrite_ore", 10); GameState.add_item(&"rock", 10)
	player.tool = Player.Tool.BUILD
	player.build_index = fi
	var face := Frames.slot_origin(col + Vector3i(0, 0, -1)) + Vector3(-1.0, 1.0, 0)
	player._update_ghost({"position": face, "normal": Vector3(1, 0, 0), "collider": null})
	var ghost_ok: bool = player._ghost_ok
	var aimed_slot = player._ghost_slot
	player._try_place()
	var placed_frame := fr.has(aimed_slot)
	player.build_index = bi
	player.build_dir = Machine.UP
	var aim_body: Node = fr.slots[aimed_slot].get_child(2)
	player._update_ghost({"position": Frames.slot_origin(aimed_slot) + Vector3(0, 1, 0), "normal": Vector3(1, 0, 0), "collider": aim_body})
	var mount_ok: bool = player._ghost_ok
	player._try_place()
	var up_belt := factory.machine_at(aimed_slot, true)
	print("build tool: frame ghost %s at %s, placed %s; belt-up ghost %s, belt %s dir %d" % [ghost_ok, aimed_slot, placed_frame,
		mount_ok, up_belt, up_belt.dir if up_belt else -1])
	ok = ok and ghost_ok and placed_frame and mount_ok and up_belt is Conveyor and up_belt.dir == Machine.UP
	# A frame with a machine in it won't come down; an empty one will.
	ok = ok and fr.remove(col) != "" and fr.remove(col + Vector3i(0, 3, 0)) == ""
	print("FRAMETEST ", "PASSED" if ok else "FAILED")
	get_tree().quit(0 if ok else 1)


func _pad_axis(axis: JoyAxis, v: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = axis
	e.axis_value = v
	Input.parse_input_event(e)


func _pad_button(b: JoyButton) -> void:
	for down in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = b
		e.pressed = down
		Input.parse_input_event(e)
		await get_tree().physics_frame
		await get_tree().physics_frame


## Drives the player with fake controller events: look with the right
## stick, drill with RT, switch tools on the D-pad, pick and place a machine.
func _padtest() -> void:
	await get_tree().physics_frame
	var ok := true
	player.frozen = false
	await _pad_button(JOY_BUTTON_DPAD_LEFT)
	print("pad mode: ", Pad.using_pad)
	ok = ok and Pad.using_pad and Pad.keys("[LMB] drill") == "[RT] drill"
	var yaw := player.rotation.y
	_pad_axis(JOY_AXIS_RIGHT_X, 1.0)
	await get_tree().create_timer(0.4).timeout
	_pad_axis(JOY_AXIS_RIGHT_X, 0.0)
	print("look turned %.2f rad" % (yaw - player.rotation.y))
	ok = ok and yaw - player.rotation.y > 0.3
	# Face the ground close by and drill with the right trigger.
	player.look_at_angles(player.rotation.y, -1.2)
	var dug := GameState.terrain_consumed
	_pad_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await get_tree().create_timer(1.5).timeout
	_pad_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	print("drilled %.2f m3" % (GameState.terrain_consumed - dug))
	ok = ok and GameState.terrain_consumed > dug
	await _pad_button(JOY_BUTTON_DPAD_UP)
	ok = ok and player.tool == player.Tool.GRADER
	await _pad_button(JOY_BUTTON_DPAD_RIGHT)
	ok = ok and player.tool == player.Tool.BUILD
	var piece = player.build_index
	await _pad_button(JOY_BUTTON_RIGHT_SHOULDER)
	print("tool %d, piece %s -> %s" % [player.tool, piece, player.build_index])
	ok = ok and player.build_index != piece
	await _pad_button(JOY_BUTTON_START)
	print("pause from Menu button: ", menus.is_open())
	ok = ok and menus.is_open()
	var k := InputEventKey.new()
	k.keycode = KEY_W
	k.pressed = true
	Input.parse_input_event(k)
	for i in 3:
		await get_tree().process_frame
	print("back to keyboard: ", not Pad.using_pad)
	ok = ok and not Pad.using_pad
	print("PADTEST ", "PASSED" if ok else "FAILED")
	get_tree().quit(0 if ok else 1)


func _uitest() -> void:
	await get_tree().physics_frame
	if uitest_stage == 0:
		Digging.bite(factory.voxel_tool, SAVETEST_HOLE, 2.0)
		GameState.add_item(&"copper_wire", 7)
		await get_tree().create_timer(0.5).timeout
		_pause()
		print("uitest paused %s, pause menu open %s" % [get_tree().paused, menus.is_open()])
		if not get_tree().paused or not menus.is_open():
			print("UITEST FAILED: pause")
			get_tree().quit(1)
			return
		uitest_stage = 1
		menus.quit_to_title.emit()
		return
	var hole := factory.voxel_tool.get_voxel_f(SAVETEST_HOLE)
	var ok := GameState.count(&"copper_wire") == 7 and hole > 0.0 and not get_tree().paused
	print("uitest continued: coil %d, hole %.2f, paused %s, pad %s" % [GameState.count(&"copper_wire"), hole,
		get_tree().paused, factory.machine_in(PAD_ORIGIN) != null])
	if factory.machine_in(PAD_ORIGIN) == null:
		ok = false
	print("UITEST ", "PASSED" if ok else "FAILED")
	get_tree().quit(0 if ok else 1)
