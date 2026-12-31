class_name Splitter
extends Machine
## Takes items in at the back and deals them out of the front, left and right
## in turn, skipping any side that has nothing to take them.

const INTERVAL := 0.25

var item: StringName = &""
var _next := 0
var _timer := 0.0


func left_cell() -> Vector3i:
	var f := forward()
	return Vector3i(cell.x + f.y, level, cell.y - f.x)


func right_cell() -> Vector3i:
	var f := forward()
	return Vector3i(cell.x - f.y, level, cell.y + f.x)


func outputs() -> Array[Vector3i]:
	return [front_cell(), left_cell(), right_cell()]


func accept(it: StringName, from: Vector3i) -> bool:
	if item != &"":
		return false
	for o in outputs():
		if faces(from, o):
			return false
	item = it
	return true


func tick(dt: float) -> void:
	spinning = item != &""
	_timer -= dt
	if item == &"" or _timer > 0.0:
		return
	_timer = INTERVAL
	var outs := outputs()
	for i in outs.size():
		var k := (_next + i) % outs.size()
		if push(item, outs[k]):
			item = &""
			_next = (k + 1) % outs.size()
			status = ""
			return
	status = "Blocked"


func describe() -> String:
	return "Splitter  %s\nIn at the back; out front, left and right in turn" % status


func held_items() -> Dictionary:
	return {item: 1} if item != &"" else {}


func save_state() -> Dictionary:
	return {"item": String(item), "next": _next}


func load_state(d: Dictionary) -> void:
	item = StringName(d.get("item", ""))
	_next = int(d.get("next", 0))
