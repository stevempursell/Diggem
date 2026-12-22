extends Node
## Gamepad support (autoload "Pad"). Adds controller buttons to the input
## actions, tracks whether the player last used a pad or the keyboard so
## prompts can name the right buttons, and drives rumble.
##
## Layout (Xbox names; the Steam Deck uses the same positions):
##   left stick move, click to sprint      right stick look, click headlamp
##   A jump / jetpack     X use (E)        Y rotate / switch (R)
##   B empty rubble (G)   RT drill, place  LT grader cut, take down
##   LB / RB pick a machine in build mode
##   D-pad left drill, up grader, right build, down scan
##   View pay a work order (U)            Menu pause

signal mode_changed(pad: bool)

## True when the last thing the player touched was a controller.
var using_pad := false

const LOOK_SPEED := 3.2 # radians a second at full stick, before sensitivity

const BUTTONS := {
	"jump": [JOY_BUTTON_A],
	"interact": [JOY_BUTTON_X],
	"rotate": [JOY_BUTTON_Y],
	"dump_rock": [JOY_BUTTON_B],
	"sprint": [JOY_BUTTON_LEFT_STICK],
	"headlamp": [JOY_BUTTON_RIGHT_STICK],
	"tool_drill": [JOY_BUTTON_DPAD_LEFT],
	"tool_grader": [JOY_BUTTON_DPAD_UP],
	"tool_build": [JOY_BUTTON_DPAD_RIGHT],
	"scan": [JOY_BUTTON_DPAD_DOWN],
	"work_order": [JOY_BUTTON_BACK],
	"pause": [JOY_BUTTON_START],
	"next_piece": [JOY_BUTTON_RIGHT_SHOULDER],
	"prev_piece": [JOY_BUTTON_LEFT_SHOULDER],
}

## [action, axis, direction]
const AXES := [
	["move_left", JOY_AXIS_LEFT_X, -1.0], ["move_right", JOY_AXIS_LEFT_X, 1.0],
	["move_forward", JOY_AXIS_LEFT_Y, -1.0], ["move_back", JOY_AXIS_LEFT_Y, 1.0],
	["look_left", JOY_AXIS_RIGHT_X, -1.0], ["look_right", JOY_AXIS_RIGHT_X, 1.0],
	["look_up", JOY_AXIS_RIGHT_Y, -1.0], ["look_down", JOY_AXIS_RIGHT_Y, 1.0],
	["primary", JOY_AXIS_TRIGGER_RIGHT, 1.0], ["secondary", JOY_AXIS_TRIGGER_LEFT, 1.0],
]

## Keyboard prompts in hint text and what a pad player presses instead.
const PROMPTS := {
	"[LMB]": "[RT]", "[RMB]": "[LT]", "[E]": "[X]", "[R]": "[Y]", "[G]": "[B]",
	"[Q]": "[D-pad down]", "[U]": "[View]", "[F]": "[R3]",
	"[Esc]": "[Menu]", "[Space]": "[A]", "[Wheel]": "[LB/RB]",
	"Press Q": "Press D-pad down", "press 3": "press D-pad right",
	"scroll to": "use LB/RB to pick", "Press E": "Press X", "E again": "X again",
	"press U": "press View", "F1 for controls.": "Pause with Menu to see the controls.",
}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in ["primary", "secondary", "next_piece", "prev_piece", "look_left", "look_right", "look_up", "look_down"]:
		if not InputMap.has_action(a):
			InputMap.add_action(a, 0.2)
	_add_mouse("primary", MOUSE_BUTTON_LEFT)
	_add_mouse("secondary", MOUSE_BUTTON_RIGHT)
	for action in BUTTONS:
		for b in BUTTONS[action]:
			var e := InputEventJoypadButton.new()
			e.button_index = b
			InputMap.action_add_event(action, e)
	for a in AXES:
		var m := InputEventJoypadMotion.new()
		m.axis = a[1]
		m.axis_value = a[2]
		InputMap.action_add_event(a[0], m)
	# Menus: B goes back as well as Esc.
	var back := InputEventJoypadButton.new()
	back.button_index = JOY_BUTTON_B
	if not InputMap.action_has_event("ui_cancel", back):
		InputMap.action_add_event("ui_cancel", back)
	using_pad = Input.get_connected_joypads().size() > 0 and DisplayServer.get_name() != "headless"


func _add_mouse(action: String, button: MouseButton) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = button
	InputMap.action_add_event(action, e)


func _input(event: InputEvent) -> void:
	var pad := using_pad
	if event is InputEventJoypadButton:
		pad = true
	elif event is InputEventJoypadMotion and absf(event.axis_value) > 0.4:
		pad = true
	elif event is InputEventKey or event is InputEventMouseButton:
		# Mouse motion alone doesn't count: Steam Input often turns the Deck's
		# trackpad or gyro into mouse motion while the player is on the pad.
		pad = false
	if pad != using_pad:
		using_pad = pad
		mode_changed.emit(pad)


## The right stick as a look delta in radians for this frame, with a
## gentle curve so small tilts aim finely.
func look(delta: float) -> Vector2:
	var v := Input.get_vector("look_left", "look_right", "look_up", "look_down", 0.15)
	return v * v.length() * LOOK_SPEED * delta


## Swaps keyboard prompts for pad buttons when the player is on a pad.
func keys(text: String) -> String:
	if not using_pad or text == "":
		return text
	for k in PROMPTS:
		text = text.replace(k, PROMPTS[k])
	return text


func rumble(weak: float, strong: float, seconds: float) -> void:
	if not using_pad or not Settings.rumble:
		return
	for id in Input.get_connected_joypads():
		Input.start_joy_vibration(id, weak, strong, seconds)
