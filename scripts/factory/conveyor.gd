class_name Conveyor
extends Machine
## Carries one item at a time toward its front cell.

const SPEED := 1.6  # cells per second

var item: StringName = &""
var progress := 0.0
var _from_y := 0.0


func accept(it: StringName, from: Vector2i) -> bool:
	if item != &"" or from == front_cell():
		return false
	item = it
	progress = 0.0
	var src := factory.machine_at(from)
	_from_y = src.base_y if src else base_y
	return true


func tick(dt: float) -> void:
	spinning = item != &""
	if item == &"":
		status = ""
		return
	progress = minf(1.0, progress + SPEED * dt)
	if progress >= 1.0:
		if push(item, front_cell()):
			item = &""
			status = ""
		else:
			status = "Blocked"


## Where the item on the belt is drawn, for the view.
func item_position() -> Vector3:
	var c := center() + Vector3(0, 0.55, 0)
	var start := c - forward3() * Factory.CELL * 0.5
	var end := c + forward3() * Factory.CELL * 0.5
	start.y = lerpf(_from_y + 0.55, c.y, 0.5)
	return start.lerp(end, progress)


func held_items() -> Dictionary:
	return {item: 1} if item != &"" else {}


func save_state() -> Dictionary:
	return {"item": String(item), "progress": progress, "from_y": _from_y}


func load_state(d: Dictionary) -> void:
	item = StringName(d.get("item", ""))
	progress = d.get("progress", 0.0)
	_from_y = d.get("from_y", base_y)
