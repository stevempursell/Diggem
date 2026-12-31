class_name Conveyor
extends Machine
## Carries one item at a time toward its front cell.

const SPEED := 1.6  # cells per second

var item: StringName = &""
var progress := 0.0
var _from_y := 0.0


func accept(it: StringName, from: Vector3i) -> bool:
	if item != &"" or faces(from, front_cell()):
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
	if dir >= 4:
		# A vertical belt on a frame: the item rides up (or down) the slot.
		var mid := center() + Vector3(0, Factory.CELL * 0.5, 0)
		return (mid - forward3() * Factory.CELL * 0.5).lerp(mid + forward3() * Factory.CELL * 0.5, progress)
	var c := center() + Vector3(0, 0.55, 0)
	var start := c - forward3() * Factory.CELL * 0.5
	var end := c + forward3() * Factory.CELL * 0.5
	start.y = lerpf(_from_y + 0.55, c.y, 0.5)
	return start.lerp(end, progress)


## [E] picks up everything riding this belt line: this belt and the belts
## joined to it either way. Feeding a belt by hand is the hopper's job.
func interact() -> String:
	var line: Array[Conveyor] = []
	var todo: Array[Conveyor] = [self]
	while not todo.is_empty() and line.size() < 200:
		var c: Conveyor = todo.pop_back()
		if line.has(c):
			continue
		line.append(c)
		var ahead := factory.machine_at(c.front_cell())
		if ahead is Conveyor and not line.has(ahead):
			todo.append(ahead)
		var behind := factory.machine_at(c.back_cell())
		if behind is Conveyor and behind.faces(behind.front_cell(), c.slot()) and not line.has(behind):
			todo.append(behind)
	var took := 0
	var left := 0
	for c in line:
		if c.item == &"":
			continue
		if GameState.add_item(c.item, 1) == 1:
			c.item = &""
			c.progress = 0.0
			took += 1
		else:
			left += 1
	if took == 0 and left == 0:
		return "Nothing on this belt. To put goods on a belt, tip them into a hopper"
	if left > 0:
		return "Picked up %d from the belt, %d left (pack full)" % [took, left]
	return "Picked up %d from the belt" % took


func describe() -> String:
	return "Conveyor\n%s\n[E] pick up what's on this belt line" % ("Carrying " + Db.item_name(item) if item != &"" else "Empty")


func held_items() -> Dictionary:
	return {item: 1} if item != &"" else {}


func save_state() -> Dictionary:
	return {"item": String(item), "progress": progress, "from_y": _from_y}


func load_state(d: Dictionary) -> void:
	item = StringName(d.get("item", ""))
	progress = d.get("progress", 0.0)
	_from_y = d.get("from_y", base_y)
