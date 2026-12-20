class_name Sorter
extends Splitter
## Like a splitter, but the chosen item goes out of the front and everything
## else out of the sides. E cycles the filter.

var filter: StringName = &"ferrite_ore"


func tick(dt: float) -> void:
	spinning = item != &""
	_timer -= dt
	if item == &"" or _timer > 0.0:
		return
	_timer = INTERVAL
	var outs: Array[Vector2i] = []
	if item == filter:
		outs.append(front_cell())
	else:
		outs.append_array([left_cell(), right_cell()])
	for i in outs.size():
		var k := (_next + i) % outs.size()
		if push(item, outs[k]):
			item = &""
			_next = (k + 1) % 2
			status = ""
			return
	status = "Blocked"


func interact() -> String:
	var ids := Db.items.keys()
	ids.sort()
	var i := ids.find(filter)
	filter = ids[(i + 1) % ids.size()]
	return "Sorter now sends %s out of the front" % Db.item_name(filter)


func describe() -> String:
	return "Sorter  %s\nFront: %s   Sides: everything else\n[E] change filter" % [status, Db.item_name(filter)]


func save_state() -> Dictionary:
	var d := super.save_state()
	d["filter"] = String(filter)
	return d


func load_state(d: Dictionary) -> void:
	super.load_state(d)
	filter = StringName(d.get("filter", "ferrite_ore"))
