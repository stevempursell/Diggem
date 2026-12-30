extends Node
## Player options, kept in user://settings.cfg.

signal changed

const FILE := "user://settings.cfg"

var mouse_sensitivity := 1.0
var invert_y := false
var master_volume := 0.8
var music_volume := 0.5
var view_distance := 160
var fullscreen := false
var fov := 78.0
## Controller look speed, and whether the pad rumbles.
var pad_sensitivity := 1.0
var rumble := true
## Light shafts and haze you can see the sun through, and a soft blur on
## the far distance. Both cost frame rate, so both can be turned off.
var volumetric_fog := true
var depth_of_field := true
## Dev: multiplies the hand drill's dig rate. Set it in user://settings.cfg
## under [dev] drill_speed, or for one run with --drillspeed=N.
var dev_drill_speed := 1.0
## Set from --drillspeed=N for one run; never saved.
var drill_speed_override := 0.0


func drill_speed() -> float:
	return drill_speed_override if drill_speed_override > 0.0 else dev_drill_speed


func _enter_tree() -> void:
	for bus_name in ["Music", "SFX"]:
		if AudioServer.get_bus_index(bus_name) < 0:
			AudioServer.add_bus()
			var idx := AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, "Master")
			# A little open-air reflection off the canyon walls, so sounds sit in
			# a place instead of in your head.
			if bus_name == "SFX":
				var verb := AudioEffectReverb.new()
				verb.room_size = 0.62
				verb.damping = 0.55
				verb.spread = 0.85
				verb.hipass = 0.15
				verb.predelay_msec = 40.0
				verb.dry = 1.0
				verb.wet = 0.11
				AudioServer.add_bus_effect(idx, verb)


func _ready() -> void:
	var c := ConfigFile.new()
	if c.load(FILE) != OK and is_steam_deck():
		# First run on a Steam Deck: fill the screen and keep the view a bit
		# shorter, since its GPU is a fraction of a desktop card.
		fullscreen = true
		view_distance = 128
		volumetric_fog = false
		depth_of_field = false
	if c.load(FILE) == OK:
		mouse_sensitivity = c.get_value("input", "mouse_sensitivity", mouse_sensitivity)
		invert_y = c.get_value("input", "invert_y", invert_y)
		master_volume = c.get_value("audio", "master_volume", master_volume)
		music_volume = c.get_value("audio", "music_volume", music_volume)
		view_distance = c.get_value("video", "view_distance", view_distance)
		fullscreen = c.get_value("video", "fullscreen", fullscreen)
		fov = c.get_value("video", "fov", fov)
		pad_sensitivity = c.get_value("input", "pad_sensitivity", pad_sensitivity)
		rumble = c.get_value("input", "rumble", rumble)
		volumetric_fog = c.get_value("video", "volumetric_fog", volumetric_fog)
		depth_of_field = c.get_value("video", "depth_of_field", depth_of_field)
		dev_drill_speed = c.get_value("dev", "drill_speed", dev_drill_speed)
	apply()


## Steam sets SteamDeck=1 for games it starts on a Deck.
static func is_steam_deck() -> bool:
	return OS.get_environment("SteamDeck") == "1"


func apply() -> void:
	var bus := AudioServer.get_bus_index("Master")
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(master_volume, 0.0001)))
	var mbus := AudioServer.get_bus_index("Music")
	if mbus >= 0:
		AudioServer.set_bus_volume_db(mbus, linear_to_db(maxf(music_volume, 0.0001)))
	if not DisplayServer.get_name() == "headless":
		var want := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
		var now := DisplayServer.window_get_mode()
		var is_full := now == DisplayServer.WINDOW_MODE_FULLSCREEN or now == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
		if is_full != fullscreen:
			DisplayServer.window_set_mode(want)
	changed.emit()


func save() -> void:
	var c := ConfigFile.new()
	c.set_value("input", "mouse_sensitivity", mouse_sensitivity)
	c.set_value("input", "invert_y", invert_y)
	c.set_value("audio", "master_volume", master_volume)
	c.set_value("audio", "music_volume", music_volume)
	c.set_value("video", "view_distance", view_distance)
	c.set_value("video", "fullscreen", fullscreen)
	c.set_value("video", "fov", fov)
	c.set_value("input", "pad_sensitivity", pad_sensitivity)
	c.set_value("input", "rumble", rumble)
	c.set_value("video", "volumetric_fog", volumetric_fog)
	c.set_value("video", "depth_of_field", depth_of_field)
	c.set_value("dev", "drill_speed", dev_drill_speed)
	c.save(FILE)
