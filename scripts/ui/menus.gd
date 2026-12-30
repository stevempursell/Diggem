class_name Menus
extends CanvasLayer
## Title screen, pause menu, settings and controls. Runs while the game is
## paused. Tells main what the player picked through signals.

signal new_game
signal continue_game
signal resumed
signal save_requested
signal quit_to_title
signal quit_game

const BG := Color(0.05, 0.07, 0.08, 0.86)
const EDGE := Color(0.62, 0.72, 0.74, 0.45)
const ACCENT := Color(0.95, 0.55, 0.15)
const TEXT := Color(0.88, 0.92, 0.92)
const TITLE_ART := "res://assets/ui/title.png"

var _root: Control
var _screen: Control
var _back_to: Callable
var in_game := false


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	_root.theme = _make_theme()


func is_open() -> bool:
	return _screen != null


func close() -> void:
	if _screen:
		_screen.queue_free()
		_screen = null
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _open(c: Control) -> void:
	if _screen:
		_screen.queue_free()
	_screen = c
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(c)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# Put focus on the first button so a controller or the arrow keys can
	# drive the menu straight away.
	_focus_first.call_deferred(c)


func _focus_first(n: Node) -> void:
	if not is_instance_valid(n):
		return
	var stack: Array[Node] = [n]
	while not stack.is_empty():
		var x: Node = stack.pop_front()
		if x is Button or x is Range:
			(x as Control).grab_focus()
			return
		stack.append_array(x.get_children())


# ---------------------------------------------------------------------------
# Screens


func show_title() -> void:
	in_game = false
	var s := Control.new()
	s.set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.04, 0.06)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	s.add_child(bg)
	if ResourceLoader.exists(TITLE_ART):
		var art := TextureRect.new()
		art.texture = load(TITLE_ART)
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		art.set_anchors_preset(Control.PRESET_FULL_RECT)
		s.add_child(art)
	var shade := ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0, 0, 0, 0.25)
	s.add_child(shade)

	var col := VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	col.position = Vector2(90, -40)
	col.grow_vertical = Control.GROW_DIRECTION_BOTH
	col.add_theme_constant_override("separation", 12)
	s.add_child(col)
	var logo := _label(col, "DIGGEM", 84, Color(1.0, 0.72, 0.3))
	logo.add_theme_constant_override("outline_size", 10)
	logo.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.04))
	var sub := _label(col, "Dig the planet. Feed the containment. Hold back the dark.", 18, TEXT)
	sub.add_theme_constant_override("outline_size", 6)
	sub.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	col.add_child(_spacer(18))
	if SaveGame.exists():
		var info := SaveGame.read()
		var g: Dictionary = info.get("game", {})
		var mins := int(g.get("play_time", 0.0) / 60.0)
		_button(col, "Continue   (tier %d, %d min)" % [int(g.get("tier", 0)), mins], func(): close(); continue_game.emit())
		_button(col, "New game", _confirm_new)
	else:
		_button(col, "New game", func(): close(); new_game.emit())
	_button(col, "Settings", func(): show_settings(show_title))
	_button(col, "Controls", func(): show_controls(show_title))
	_button(col, "Quit", func(): quit_game.emit())
	var ver := _label(s, "Alpha prototype", 13, Color(1, 1, 1, 0.5))
	ver.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	ver.position += Vector2(20, -30)
	_open(s)


func _confirm_new() -> void:
	var p := _panel("Start over?")
	_label(p, "This replaces your saved planet. The old save is deleted.", 16, TEXT)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	p.add_child(row)
	_button(row, "Start over", func(): close(); new_game.emit())
	_button(row, "Back", show_title)


func show_pause() -> void:
	in_game = true
	var p := _panel("PAUSED")
	_button(p, "Resume", func(): close(); resumed.emit())
	_button(p, "Save", func(): save_requested.emit(); Sfx.play("message", -4.0))
	_button(p, "Settings", func(): show_settings(show_pause))
	_button(p, "Controls", func(): show_controls(show_pause))
	_button(p, "Save and quit to title", func(): quit_to_title.emit())
	_button(p, "Save and quit", func(): quit_game.emit())


func show_controls(back: Callable) -> void:
	var p := _panel("CONTROLS")
	_label(p, Hud.HELP_TEXT, 15, TEXT)
	_button(p, "Back", back)


func show_settings(back: Callable) -> void:
	var p := _panel("SETTINGS")
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 8)
	p.add_child(grid)
	_slider(grid, "Mouse sensitivity", 0.2, 3.0, 0.05, Settings.mouse_sensitivity, func(v): Settings.mouse_sensitivity = v)
	_check(grid, "Invert look Y", Settings.invert_y, func(v): Settings.invert_y = v)
	_slider(grid, "Controller look speed", 0.3, 2.5, 0.05, Settings.pad_sensitivity, func(v): Settings.pad_sensitivity = v)
	_check(grid, "Controller rumble", Settings.rumble, func(v): Settings.rumble = v)
	_slider(grid, "Field of view", 60.0, 100.0, 1.0, Settings.fov, func(v): Settings.fov = v)
	_slider(grid, "View distance (m)", 96.0, 256.0, 16.0, Settings.view_distance, func(v): Settings.view_distance = int(v))
	_slider(grid, "Master volume", 0.0, 1.0, 0.05, Settings.master_volume, func(v): Settings.master_volume = v)
	_slider(grid, "Music volume", 0.0, 1.0, 0.05, Settings.music_volume, func(v): Settings.music_volume = v)
	_check(grid, "Fullscreen", Settings.fullscreen, func(v): Settings.fullscreen = v)
	_check(grid, "Volumetric fog", Settings.volumetric_fog, func(v): Settings.volumetric_fog = v)
	_check(grid, "Distance blur", Settings.depth_of_field, func(v): Settings.depth_of_field = v)
	_button(p, "Back", func(): Settings.save(); back.call())


# ---------------------------------------------------------------------------
# Building blocks


func _panel(title: String) -> VBoxContainer:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.45)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	# Same instrument-panel look as the HUD: dark glass, a thin accent rule on top.
	sb.bg_color = Color(0.035, 0.045, 0.055, 0.9)
	sb.border_color = ACCENT
	sb.border_width_top = 2
	sb.set_corner_radius_all(2)
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 8
	sb.set_content_margin_all(26)
	pc.add_theme_stylebox_override("panel", sb)
	dim.add_child(pc)
	pc.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	pc.grow_horizontal = Control.GROW_DIRECTION_BOTH
	pc.grow_vertical = Control.GROW_DIRECTION_BOTH
	pc.custom_minimum_size = Vector2(420, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	pc.add_child(v)
	_label(v, title, 26, ACCENT)
	_open(dim)
	return v


func _spacer(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = h
	return c


func _label(parent: Node, text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l


func _button(parent: Node, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(320, 44)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.pressed.connect(func(): Sfx.play("ui", -6.0); cb.call())
	b.mouse_entered.connect(func(): Sfx.play("ui", -18.0, 1.6))
	parent.add_child(b)
	return b


func _slider(grid: GridContainer, text: String, lo: float, hi: float, step: float, value: float, cb: Callable) -> void:
	_label(grid, text, 15, TEXT)
	var row := HBoxContainer.new()
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = value
	s.custom_minimum_size = Vector2(200, 24)
	var vl := _label(row, "", 14, TEXT)
	vl.custom_minimum_size.x = 48
	var fmt := func(v: float) -> String: return str(int(v)) if step >= 1.0 else "%.2f" % v
	vl.text = fmt.call(value)
	s.value_changed.connect(func(v): cb.call(v); vl.text = fmt.call(v); Settings.apply())
	row.add_child(s)
	row.move_child(s, 0)
	grid.add_child(row)


func _check(grid: GridContainer, text: String, value: bool, cb: Callable) -> void:
	_label(grid, text, 15, TEXT)
	var c := CheckBox.new()
	c.button_pressed = value
	c.toggled.connect(func(v): cb.call(v); Settings.apply())
	grid.add_child(c)


func _make_theme() -> Theme:
	var t := Theme.new()
	t.default_font = Hud.hud_font()
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.035, 0.045, 0.055, 0.72)
	normal.border_color = Color(EDGE, 0.3)
	normal.border_width_left = 2
	normal.set_corner_radius_all(2)
	normal.content_margin_left = 16
	normal.content_margin_right = 16
	normal.content_margin_top = 8
	normal.content_margin_bottom = 8
	var hover := normal.duplicate()
	hover.bg_color = Color(0.12, 0.08, 0.04, 0.9)
	hover.border_color = ACCENT
	hover.border_width_left = 4
	var pressed := hover.duplicate()
	pressed.bg_color = Color(0.35, 0.2, 0.08)
	t.set_stylebox("normal", "Button", normal)
	t.set_stylebox("hover", "Button", hover)
	t.set_stylebox("pressed", "Button", pressed)
	t.set_stylebox("focus", "Button", hover)
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_hover_color", "Button", Color(1.0, 0.85, 0.6))
	t.set_font_size("font_size", "Button", 18)
	return t


func _unhandled_input(event: InputEvent) -> void:
	if in_game and is_open() and (event.is_action_pressed("pause") or (event is InputEventJoypadButton and event.is_action_pressed("ui_cancel"))):
		close()
		resumed.emit()
		get_viewport().set_input_as_handled()
