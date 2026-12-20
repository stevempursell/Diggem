class_name Hud
extends CanvasLayer
## The on-screen readouts, built in code. Reads GameState, the player and the
## storm; changes none of them.

const PANEL_BG := Color(0.07, 0.09, 0.1, 0.72)
const PANEL_EDGE := Color(0.62, 0.72, 0.74, 0.45)
const ACCENT := Color(0.95, 0.55, 0.15)
const TEXT := Color(0.86, 0.9, 0.9)

var player: Player
var hazards: Hazards
var factory: Factory
var clock: DayCycle
var objectives: Objectives

var _tier_label: Label
var _tier_bar: ProgressBar
var _tier_needs: Label
var _consumed: Label
var _power_bar: ProgressBar
var _power_label: Label
var _storm_label: Label
var _pack: Label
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
var _saved: Label


func _ready() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# Top left: containment tier and what the next delivery needs.
	var tl := _panel(root, Control.PRESET_TOP_LEFT, Vector2(20, 20), Vector2(300, 0))
	var v := VBoxContainer.new()
	tl.add_child(v)
	_tier_label = _label(v, "CONTAINMENT TIER 0", 17)
	_tier_bar = _bar(v, ACCENT)
	_tier_needs = _label(v, "", 13, TEXT.darkened(0.15))
	_goal_panel = PanelContainer.new()
	_goal_panel.add_theme_stylebox_override("panel", _style(ACCENT.darkened(0.2), Color(0.12, 0.08, 0.04, 0.75)))
	v.add_child(_goal_panel)
	var gv := VBoxContainer.new()
	_goal_panel.add_child(gv)
	_label(gv, "NEXT", 12, ACCENT)
	_goal = _label(gv, "", 14)
	_goal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_goal.custom_minimum_size.x = 270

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
	_pack = _label(bl, "", 14)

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
	for name in ["1  DRILL", "2  GRADER", "3  BUILD"]:
		var p := PanelContainer.new()
		p.custom_minimum_size = Vector2(110, 44)
		var l := _label(p, name, 15)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		slots.add_child(p)
		_slots.append(p)

	# Right side: build menu.
	_build_panel = _panel(root, Control.PRESET_CENTER_RIGHT, Vector2(-20, 0), Vector2(260, 0))
	_build_list = _label(_build_panel, "", 14)

	# Centre: crosshair, what you are looking at, messages.
	_crosshair = Control.new()
	_crosshair.set_anchors_preset(Control.PRESET_CENTER)
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crosshair.draw.connect(func():
		_crosshair.draw_circle(Vector2.ZERO, 3.0, Color(1, 1, 1, 0.85))
		_crosshair.draw_arc(Vector2.ZERO, 9.0, 0, TAU, 24, Color(1, 1, 1, 0.35), 1.5))
	root.add_child(_crosshair)
	_aim = _label(root, "", 15)
	_aim.set_anchors_preset(Control.PRESET_CENTER)
	_aim.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_aim.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_aim.position += Vector2(-250, 26)
	_aim.custom_minimum_size = Vector2(500, 0)
	_aim.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	_aim.add_theme_constant_override("shadow_offset_x", 1)
	_aim.add_theme_constant_override("shadow_offset_y", 1)

	_messages = VBoxContainer.new()
	_messages.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_messages.position.y = 150
	_messages.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_messages)
	GameState.message.connect(_on_message)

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
1 Hand drill: hold LMB to carve rock. Coloured bands are ore.
2 Grader: hold LMB to level a build cell at that height,
   RMB to cut it one step lower. Fills holes with rock from your pack.
3 Build: wheel to choose, R to rotate, LMB to place, RMB to take down.
E use a machine (tip ore in, take goods out, load the launch pad)
G dump the rock in your pack     F headlamp     F1 this help
Esc pause and settings     F5 save (it also saves every 2 minutes)

Smelt ore into plate, coil and cells, and launch them from the pad.
Every delivery adds a containment station and pushes the black hole back.
Ion storms drain suit power in the open: get under rock or to the lander.
Machines share the site's power: solar by day, batteries for the night,
lumen generators once you reach tier 2."""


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


func _style(border := PANEL_EDGE, bg := PANEL_BG) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(1)
	s.set_corner_radius_all(6)
	s.content_margin_left = 14
	s.content_margin_right = 14
	s.content_margin_top = 10
	s.content_margin_bottom = 10
	return s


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


func _on_message(text: String) -> void:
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


func _process(_delta: float) -> void:
	_tier_label.text = "CONTAINMENT TIER %d" % GameState.tier
	_tier_bar.value = GameState.delivery_progress()
	var needs: Array[String] = ["Next delivery:"]
	var req := GameState.current_requirements()
	for id in req:
		needs.append("  %s  %d / %d" % [Db.item_name(id), GameState.delivered.get(id, 0), req[id]])
	_tier_needs.text = "\n".join(needs)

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
			Hazards.Phase.CALM: _storm_label.text = "Weather calm. Next storm in %d s" % int(hazards.time_left)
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
		_goal.text = objectives.current()

	var lines: Array[String] = ["PACK  %d / %d" % [GameState.pack_total(), GameState.pack_capacity()]]
	var ids := GameState.inventory.keys()
	ids.sort()
	for id in ids:
		lines.append("%s  %d" % [Db.item_name(id), GameState.inventory[id]])
	_pack.text = "\n".join(lines)

	if player:
		_aim.text = player.aim_info
		_hint.text = player.tool_hint
		for i in _slots.size():
			var on := i == int(player.tool)
			_slots[i].add_theme_stylebox_override("panel", _style(ACCENT if on else PANEL_EDGE, PANEL_BG if on else Color(PANEL_BG, 0.5)))
		_build_panel.visible = player.tool == Player.Tool.BUILD
		if _build_panel.visible:
			var b: Array[String] = ["BUILD"]
			for i in Db.machines.size():
				var m: MachineDef = Db.machines[i]
				var mark := ">" if i == player.build_index else " "
				var lock := "  (tier %d)" % m.unlock_tier if m.unlock_tier > GameState.tier else ""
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
