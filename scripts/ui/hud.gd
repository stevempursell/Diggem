class_name Hud
extends CanvasLayer
## The on-screen readouts, built in code. Reads GameState, the player and the
## storm; changes none of them.

const PANEL_BG := Color(0.035, 0.045, 0.055, 0.66)
const PANEL_EDGE := Color(0.62, 0.72, 0.74, 0.28)
const ACCENT := Color(0.95, 0.55, 0.15)
const TEXT := Color(0.86, 0.9, 0.9)

var player: Player
var hazards: Hazards
var factory: Factory
var clock: DayCycle
var objectives: Objectives
var quakes: Quakes
var ejecta: Ejecta
var lander_pos := Vector3.ZERO

var _tier_label: Label
var _tier_bar: ProgressBar
var _tier_needs: RichTextLabel
var _consumed: Label
var _power_bar: ProgressBar
var _power_label: Label
var _storm_label: Label
var _pack: RichTextLabel
var _hint: Label
var _aim: Label
var _messages: VBoxContainer
var _slots: Array[PanelContainer] = []
var _build_list: Label
var _build_panel: PanelContainer
var _help: PanelContainer
var _loading: ColorRect
var _crosshair: Control
var _grid_label: Label
var _grid_bar: ProgressBar
var _clock_label: Label
var _goal: Label
var _goal_panel: PanelContainer
var _request: RichTextLabel
var _saved: Label
var _strain_label: Label
var _strain_bar: ProgressBar
var _compass: Control
var _font: Font


func _ready() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = _make_theme()
	add_child(root)

	# Top left: containment tier and what the next delivery needs.
	var tl := _panel(root, Control.PRESET_TOP_LEFT, Vector2(20, 20), Vector2(300, 0))
	var v := VBoxContainer.new()
	tl.add_child(v)
	_tier_label = _label(v, "CONTAINMENT TIER 0", 17)
	_tier_bar = _bar(v, ACCENT)
	_tier_needs = _rich(v, 13)
	_strain_label = _label(v, "STRAIN", 12, Color(0.8, 0.6, 1.0))
	_strain_bar = _bar(v, Color(0.72, 0.45, 1.0))
	_goal_panel = PanelContainer.new()
	_goal_panel.add_theme_stylebox_override("panel", _style(ACCENT.darkened(0.2), Color(0.12, 0.08, 0.04, 0.75)))
	v.add_child(_goal_panel)
	var gv := VBoxContainer.new()
	_goal_panel.add_child(gv)
	_label(gv, "NEXT", 12, ACCENT)
	_goal = _label(gv, "", 14)
	_goal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_goal.custom_minimum_size.x = 270
	_request = _rich(v, 13)
	_request.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_request.custom_minimum_size.x = 290

	# Top right: terrain consumed, suit power, storm.
	var tr := _panel(root, Control.PRESET_TOP_RIGHT, Vector2(-20, 20), Vector2(280, 0))
	var v2 := VBoxContainer.new()
	tr.add_child(v2)
	_label(v2, "TERRAIN CONSUMED", 13, TEXT.darkened(0.2)).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_consumed = _label(v2, "0 m3", 24)
	_consumed.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_power_label = _label(v2, "SUIT POWER", 13, TEXT.darkened(0.2))
	_power_bar = _bar(v2, Color(0.35, 0.85, 0.95))
	_storm_label = _label(v2, "", 14, Color(0.8, 0.65, 1.0))
	_clock_label = _label(v2, "", 14, TEXT.darkened(0.1))
	_grid_label = _label(v2, "SITE POWER", 13, TEXT.darkened(0.2))
	_grid_bar = _bar(v2, Color(0.95, 0.85, 0.3))

	# Bottom left: the pack.
	var bl := _panel(root, Control.PRESET_BOTTOM_LEFT, Vector2(20, -20), Vector2(230, 0))
	_pack = _rich(bl, 14)
	_pack.custom_minimum_size.x = 200

	# Bottom centre: tool slots and the current tool's controls.
	var bottom := VBoxContainer.new()
	bottom.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	bottom.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bottom.position.y -= 20
	bottom.alignment = BoxContainer.ALIGNMENT_END
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bottom)
	_hint = _label(bottom, "", 14, TEXT)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var slots := HBoxContainer.new()
	slots.alignment = BoxContainer.ALIGNMENT_CENTER
	slots.add_theme_constant_override("separation", 10)
	bottom.add_child(slots)
	for name in ["DRILL", "GRADER", "BUILD"]:
		var p := PanelContainer.new()
		p.custom_minimum_size = Vector2(104, 38)
		var l := _rich(p, 14)
		l.text = "[color=#%s]%d[/color]  %s" % [ACCENT.to_html(false), _slots.size() + 1, name]
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		slots.add_child(p)
		_slots.append(p)

	# Right side: build menu.
	_build_panel = _panel(root, Control.PRESET_CENTER_RIGHT, Vector2(-20, 0), Vector2(260, 0))
	_build_list = _label(_build_panel, "", 14)

	# Top centre: compass.
	_font = hud_font()
	_compass = Control.new()
	_compass.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_compass.custom_minimum_size = Vector2(COMPASS_W, 34)
	_compass.size = Vector2(COMPASS_W, 34)
	_compass.position = Vector2(-COMPASS_W * 0.5, 22)
	_compass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_compass.draw.connect(_draw_compass)
	root.add_child(_compass)

	# Centre: crosshair, what you are looking at, messages.
	_crosshair = Control.new()
	_crosshair.set_anchors_preset(Control.PRESET_CENTER)
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crosshair.draw.connect(func():
		_crosshair.draw_circle(Vector2.ZERO, 3.0, Color(1, 1, 1, 0.85))
		_crosshair.draw_arc(Vector2.ZERO, 9.0, 0, TAU, 24, Color(1, 1, 1, 0.35), 1.5))
	root.add_child(_crosshair)
	_tally_box = VBoxContainer.new()
	_tally_box.set_anchors_preset(Control.PRESET_CENTER)
	_tally_box.position += Vector2(70, -34)
	_tally_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tally_box.add_theme_constant_override("separation", 0)
	root.add_child(_tally_box)
	GameState.picked_up.connect(_on_picked_up)
	# Centred just under the crosshair: a full-screen centre box pushed down a little.
	var aim_box := CenterContainer.new()
	aim_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(aim_box)
	aim_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	aim_box.offset_top = 90
	_aim = _label(aim_box, "", 15)
	_aim.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_aim.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	_aim.add_theme_constant_override("shadow_offset_x", 1)
	_aim.add_theme_constant_override("shadow_offset_y", 1)
	# A dark plate behind it, so it reads over a white hull or a bright sky.
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color(0.03, 0.04, 0.05, 0.6)
	plate.set_corner_radius_all(2)
	plate.content_margin_left = 8
	plate.content_margin_right = 8
	plate.content_margin_top = 3
	plate.content_margin_bottom = 3
	_aim.add_theme_stylebox_override("normal", plate)

	_messages = VBoxContainer.new()
	_messages.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_messages.position.y = 150
	_messages.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_messages)
	GameState.message.connect(_on_message)
	GameState.radio.connect(_on_radio)

	_help = _panel(root, Control.PRESET_CENTER, Vector2.ZERO, Vector2(560, 0))
	_label(_help, HELP_TEXT, 15)
	_help.visible = false

	_saved = _label(root, "Saved", 15, Color(0.7, 1.0, 0.75))
	_saved.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_saved.position += Vector2(-90, -40)
	_saved.modulate.a = 0.0

	_loading = ColorRect.new()
	_loading.color = Color(0.03, 0.05, 0.06)
	_loading.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(_loading)
	var ll := _label(_loading, "LANDING...", 28)
	ll.set_anchors_preset(Control.PRESET_CENTER)
	ll.position -= Vector2(70, 20)


const HELP_TEXT := """DIGGEM  prototype controls

WASD move   Shift sprint   Space jump, hold in the air to jetpack
1 Hand drill: hold LMB to grind into rock. Crystal clusters mark ore.
2 Grader: hold LMB to level a build cell at that height,
   RMB to cut it one step lower. Fills holes with rubble from your canister.
3 Build: wheel to choose, R to rotate, LMB to place, RMB to take down.
   Frames bolt onto any rock face; machines mount in them, and a belt in a
   frame turned with R carries straight up or down.
E use a machine (tip ore in, take goods out, load the launch pad)
R on a fabricator switches iron between plate and rod; on an assembler, what it builds
U at the lander: in build mode, pay the work order for the picked machine;
   otherwise order the next drill. Rock hardens at 16, 40 and 70 m down.
Q survey scanner: shows ore hidden in the rock around you
G empty the rubble canister     F headlamp     F1 this help
Esc pause and settings     F5 save (it also saves every 2 minutes)

Smelt ore into ingots, press them into plate, rod and wire, and launch
them from the pad. Each rocket carries 250 items and eases Strain; finishing
a contract adds a containment station and opens the next tier.
Ion storms drain suit power in the open, ground rockets and starve solar:
get under rock or to the lander. From tier 4 Shearite falls out of the sky.
Smelters and the burner generator burn cinderite, the green ore.
Machines share the site's power: solar by day, batteries for the night,
lumen generators once you reach tier 2.

CONTROLLER (Steam Deck or any Xbox-style pad)
Left stick move, click to sprint     Right stick look, click headlamp
A jump, hold to jetpack     RT drill / place     LT grader cut / take down
X use     Y rotate or switch     B empty rubble     View pay a work order
D-pad: left drill, up grader, right build, down scan
LB / RB pick a machine to build     Menu pause"""


const COMPASS_W := 560.0
const COMPASS_SPAN := PI * 0.5  # degrees shown either side of straight ahead


func _bearing(v: Vector3) -> float:
	return atan2(v.x, -v.z)


func _draw_compass() -> void:
	if player == null:
		return
	var c := _compass
	var w := COMPASS_W
	var mid := w * 0.5
	c.draw_rect(Rect2(0, 0, w, 26), Color(0.05, 0.06, 0.07, 0.55))
	var heading := -player.rotation.y
	var to_x := func(b: float) -> float:
		return mid + wrapf(b - heading, -PI, PI) / COMPASS_SPAN * mid
	var names := {0: "N", 45: "NE", 90: "E", 135: "SE", 180: "S", 225: "SW", 270: "W", 315: "NW"}
	for deg in range(0, 360, 15):
		var x: float = to_x.call(deg_to_rad(deg))
		if x < 4 or x > w - 4:
			continue
		if names.has(deg):
			var t: String = names[deg]
			var fs := 15 if t.length() == 1 else 12
			var col := ACCENT if deg == 0 else TEXT
			var tw := _font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			c.draw_string(_font, Vector2(x - tw * 0.5, 18), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
		else:
			c.draw_line(Vector2(x, 18), Vector2(x, 24), Color(1, 1, 1, 0.35), 1.0)
	var here := player.global_position
	var marks: Array = [[lander_pos, Color(0.4, 0.9, 1.0), "Lander"]]
	if factory:
		for m in factory.machines:
			if m is LaunchPad:
				marks.append([m.center(), ACCENT, "Pad"])
	if quakes and quakes._marker_time > 0.0:
		marks.append([quakes.last_fissure, Color(1.0, 0.75, 0.4), "Fissure"])
	if ejecta:
		for e in ejecta.markers():
			marks.append([e[0], Color(0.95, 0.6, 1.0), e[1]])
	marks.append([here + SkyRig.HOLE_DIR * 1000.0, Color(0.8, 0.55, 1.0), ""])
	var used: Array[Rect2] = []
	for mk in marks:
		var p: Vector3 = mk[0]
		var d := Vector2(p.x - here.x, p.z - here.z).length()
		if d < 4.0:
			continue
		var raw: float = to_x.call(_bearing(p - here))
		var x := clampf(raw, 6, w - 6)
		var col: Color = mk[1]
		if raw != x:
			col.a = 0.45
		c.draw_colored_polygon(PackedVector2Array([Vector2(x - 5, 26), Vector2(x + 5, 26), Vector2(x, 31)]), col)
		if mk[2] != "" and raw == x:
			var label := "%s %d m" % [mk[2], int(d)]
			var lw := _font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
			var r := Rect2(x - lw * 0.5 - 3, 34, lw + 6, 13)
			for u in used:
				if u.intersects(r):
					r.position.y = u.position.y + 13
			used.append(r)
			c.draw_string(_font, Vector2(r.position.x + 3, r.position.y + 10), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, col)
	c.draw_line(Vector2(mid, 0), Vector2(mid, 6), Color(1, 1, 1, 0.8), 2.0)


func flash_saved() -> void:
	var tw := create_tween()
	_saved.modulate.a = 1.0
	tw.tween_interval(1.2)
	tw.tween_property(_saved, "modulate:a", 0.0, 0.8)


func hide_loading() -> void:
	var tw := create_tween()
	tw.tween_property(_loading, "modulate:a", 0.0, 0.8)
	tw.tween_callback(_loading.hide)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("help"):
		_help.visible = not _help.visible


## A thin, square instrument panel: dark glass, a hairline edge, and a
## brighter rule along the top.
func _style(border := PANEL_EDGE, bg := PANEL_BG) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(1)
	s.border_width_top = 2
	s.set_corner_radius_all(2)
	s.content_margin_left = 12
	s.content_margin_right = 12
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	s.shadow_color = Color(0, 0, 0, 0.25)
	s.shadow_size = 6
	return s


static var _hud_font: Font


## A condensed, engineered face where the system has one (Bahnschrift on
## Windows), else the default.
static func hud_font() -> Font:
	if _hud_font == null:
		var f := SystemFont.new()
		f.font_names = PackedStringArray(["Bahnschrift", "DIN Alternate", "Roboto Condensed", "DejaVu Sans Condensed", "Segoe UI"])
		f.font_weight = 500
		f.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
		_hud_font = f
	return _hud_font


func _make_theme() -> Theme:
	var t := Theme.new()
	t.default_font = hud_font()
	t.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0.6))
	t.set_constant("shadow_offset_x", "Label", 1)
	t.set_constant("shadow_offset_y", "Label", 1)
	t.set_color("font_shadow_color", "RichTextLabel", Color(0, 0, 0, 0.6))
	t.set_constant("shadow_offset_x", "RichTextLabel", 1)
	t.set_constant("shadow_offset_y", "RichTextLabel", 1)
	return t


func _rich(parent: Node, size: int, color := TEXT) -> RichTextLabel:
	var l := RichTextLabel.new()
	l.bbcode_enabled = true
	l.fit_content = true
	l.scroll_active = false
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.add_theme_font_size_override("normal_font_size", size)
	l.add_theme_color_override("default_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


## An item name with a swatch of its colour in front.
func _item_tag(id: StringName) -> String:
	return "[color=#%s]■[/color] %s" % [Db.item_color(id).to_html(false), Db.item_name(id)]


func _panel(parent: Control, preset: int, offset: Vector2, min_size: Vector2) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _style())
	p.custom_minimum_size = min_size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	p.set_anchors_and_offsets_preset(preset)
	if preset in [Control.PRESET_TOP_RIGHT, Control.PRESET_CENTER_RIGHT, Control.PRESET_BOTTOM_RIGHT]:
		p.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	if preset in [Control.PRESET_BOTTOM_LEFT, Control.PRESET_BOTTOM_RIGHT]:
		p.grow_vertical = Control.GROW_DIRECTION_BEGIN
	if preset in [Control.PRESET_CENTER, Control.PRESET_CENTER_RIGHT]:
		p.grow_vertical = Control.GROW_DIRECTION_BOTH
	if preset == Control.PRESET_CENTER:
		p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.position += offset
	return p


func _label(parent: Node, text: String, size: int, color := TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _bar(parent: Node, color: Color) -> ProgressBar:
	var b := ProgressBar.new()
	b.custom_minimum_size = Vector2(0, 8)
	b.show_percentage = false
	b.max_value = 1.0
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(1, 1, 1, 0.1)
	bg.set_corner_radius_all(3)
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	fill.set_corner_radius_all(3)
	b.add_theme_stylebox_override("background", bg)
	b.add_theme_stylebox_override("fill", fill)
	parent.add_child(b)
	return b


## A running tally beside the crosshair of what the drill just pulled out:
## "+14 Ferrite" counts up while you keep cutting, then fades.
const TALLY_SECONDS := 2.4
var _tally_box: VBoxContainer
var _tally: Dictionary = {}  # item id -> {n, left, label}


func _on_picked_up(id: StringName, n: int) -> void:
	var e: Dictionary = _tally.get(id, {})
	if e.is_empty():
		var col := Db.item_color(id).lerp(Color.WHITE, 0.35)
		var l := _label(_tally_box, "", 18, col)
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
		l.add_theme_constant_override("shadow_offset_x", 1)
		l.add_theme_constant_override("shadow_offset_y", 1)
		e = {"n": 0, "label": l}
		_tally[id] = e
	e.n += n
	e.left = TALLY_SECONDS
	(e.label as Label).text = "+%d %s" % [e.n, Db.item_name(id)]
	(e.label as Label).modulate.a = 1.0


func _update_tally(delta: float) -> void:
	for id in _tally.keys():
		var e: Dictionary = _tally[id]
		e.left -= delta
		(e.label as Label).modulate.a = clampf(e.left / 0.6, 0.0, 1.0)
		if e.left <= 0.0:
			(e.label as Label).queue_free()
			_tally.erase(id)


func _on_message(text: String) -> void:
	text = Pad.keys(text)
	Sfx.play("message", -14.0)
	var row := CenterContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_messages.add_child(row)
	var pc := PanelContainer.new()
	var sb := _style(Color(0, 0, 0, 0), Color(0.05, 0.06, 0.07, 0.62))
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	pc.add_theme_stylebox_override("panel", sb)
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(pc)
	var l := _label(pc, text, 16, Color(1.0, 0.92, 0.75))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	while _messages.get_child_count() > 4:
		var old := _messages.get_child(0)
		_messages.remove_child(old)
		old.queue_free()
	var tw := row.create_tween()
	tw.tween_interval(6.0)
	tw.tween_property(row, "modulate:a", 0.0, 1.2)
	tw.tween_callback(row.queue_free)


func _on_radio(text: String) -> void:
	Sfx.play("radio", -8.0)
	var row := CenterContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_messages.add_child(row)
	var pc := PanelContainer.new()
	var sb := _style(Color(0.4, 0.9, 1.0, 0.6), Color(0.03, 0.08, 0.1, 0.78))
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	pc.add_theme_stylebox_override("panel", sb)
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.custom_minimum_size.x = 520
	row.add_child(pc)
	var v := VBoxContainer.new()
	pc.add_child(v)
	_label(v, "LATTICE CONTROL", 11, Color(0.45, 0.9, 1.0))
	var l := _label(v, text, 16, Color(0.9, 0.97, 1.0))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 490
	while _messages.get_child_count() > 4:
		var old := _messages.get_child(0)
		_messages.remove_child(old)
		old.queue_free()
	var tw := row.create_tween()
	tw.tween_interval(9.0)
	tw.tween_property(row, "modulate:a", 0.0, 1.2)
	tw.tween_callback(row.queue_free)


func _process(_delta: float) -> void:
	_update_tally(_delta)
	_tier_label.text = "CONTAINMENT TIER %d" % GameState.tier
	_tier_bar.value = GameState.delivery_progress()
	var needs: Array[String] = ["[color=#9aa6a8]NEXT DELIVERY[/color]"]
	var req := GameState.current_requirements()
	for id in req:
		var got: int = GameState.delivered.get(id, 0)
		needs.append("%s  [color=#%s]%d / %d[/color]" % [_item_tag(id), "8fe39a" if got >= req[id] else "dfe6e6", got, req[id]])
	_tier_needs.text = "\n".join(needs)
	_strain_label.text = "STRAIN %d" % int(GameState.strain)
	_strain_bar.value = GameState.strain01()

	_consumed.text = "%s m3" % _thousands(int(GameState.terrain_consumed))
	_power_bar.value = GameState.suit_power / GameState.max_suit_power
	var power_note := ""
	if player:
		if player.charging:
			power_note = "  charging"
		elif player.exposed and hazards and hazards.intensity > 0.3:
			power_note = "  EXPOSED"
		elif not player.exposed:
			power_note = "  sheltered"
	_power_label.text = "SUIT POWER %d%s" % [int(GameState.suit_power), power_note]
	if hazards:
		match hazards.phase:
			Hazards.Phase.CALM:
				if hazards.active():
					_storm_label.text = "Weather calm. Next storm in %d s" % int(hazards.time_left)
				else:
					_storm_label.text = "Skies quiet"
			Hazards.Phase.WARNING: _storm_label.text = "ION STORM IN %d s" % int(hazards.time_left)
			Hazards.Phase.STORM: _storm_label.text = "ION STORM  %d s left" % int(hazards.time_left)

	if clock:
		_clock_label.text = "%s  %s" % [clock.clock_text(), "night" if clock.is_night() else "day"]
	if factory:
		var supplied := factory.power_supplied
		var wanted := factory.power_wanted
		var batt := ""
		var cap := 0.0
		var stored := 0.0
		for m in factory.machines:
			if m is Battery:
				cap += Battery.CAPACITY_KJ
				stored += m.charge
		if cap > 0.0:
			batt = "   battery %d%%" % int(100.0 * stored / cap)
		_grid_label.text = "SITE POWER %d / %d kW%s" % [int(round(supplied)), int(round(wanted)), batt]
		_grid_bar.value = factory.power_ratio
	if objectives:
		_goal.text = Pad.keys(objectives.current())
	var open_req := GameState.current_request()
	_request.visible = open_req != null and GameState._request_announced == open_req.id
	if _request.visible:
		var parts: Array[String] = []
		for id in open_req.items:
			var have := mini(GameState.count(id), int(open_req.items[id]))
			parts.append("%s  [color=#%s]%d / %d[/color]" % [_item_tag(id), "8fe39a" if have >= int(open_req.items[id]) else "dfe6e6", have, int(open_req.items[id])])
		_request.text = "[color=#5fd3e6]FIELD REQUEST[/color]  [color=#9aa6a8]%s[/color]\n%s" % [open_req.title.get_slice(" for ", 1) if " for " in open_req.title else "", "\n".join(parts)]
	_compass.queue_redraw()

	var full := GameState.pack_total() >= GameState.pack_capacity()
	var lines: Array[String] = ["[color=#9aa6a8]PACK[/color]  [color=#%s]%d / %d[/color]" % ["ff8a4a" if full else "dfe6e6", GameState.pack_total(), GameState.pack_capacity()],
		"[color=#9aa6a8]RUBBLE[/color]  %d / %d" % [GameState.rubble, GameState.rubble_capacity()]]
	var ids := GameState.inventory.keys()
	ids.sort()
	for id in ids:
		lines.append("%s  %d" % [_item_tag(id), GameState.inventory[id]])
	_pack.text = "\n".join(lines)

	if player:
		_aim.text = Pad.keys(player.aim_info)
		_aim.visible = player.aim_info != ""
		_hint.text = Pad.keys(player.tool_hint)
		for i in _slots.size():
			var on := i == int(player.tool)
			_slots[i].add_theme_stylebox_override("panel", _style(ACCENT if on else PANEL_EDGE, PANEL_BG if on else Color(PANEL_BG, 0.5)))
		_build_panel.visible = player.tool == Player.Tool.BUILD
		if _build_panel.visible:
			var b: Array[String] = ["BUILD"]
			for i in Db.machines.size():
				var m: MachineDef = Db.machines[i]
				var mark := ">" if i == player.build_index else " "
				var lock := ""
				if m.unlock_tier > GameState.tier:
					lock = "  (tier %d)" % m.unlock_tier
				elif not GameState.is_unlocked(m):
					lock = "  (work order)"
				b.append("%s %s%s" % [mark, m.display_name, lock])
			var sel: MachineDef = Db.machines[player.build_index]
			b.append("")
			b.append(sel.description)
			_build_list.text = "\n".join(b)
			_build_list.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_build_list.custom_minimum_size.x = 232


func _thousands(n: int) -> String:
	var s := str(n)
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return s + out
