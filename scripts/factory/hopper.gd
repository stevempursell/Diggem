class_name Hopper
extends Machine
## A bin. Takes items from conveyors or from the player, and feeds them out of
## its chute (the front) one at a time.

const CAPACITY := 200
const OUT_INTERVAL := 0.4

var contents: Dictionary = {}
var order: Array[StringName] = []
var _timer := 0.0


func _store(id: StringName, n: int) -> int:
	var fit := mini(n, CAPACITY - _sum(contents))
	if fit <= 0:
		return 0
	_add(contents, id, fit)
	for i in fit:
		order.append(id)
	return fit


func accept(it: StringName, _from: Vector2i) -> bool:
	return _store(it, 1) == 1


func tick(dt: float) -> void:
	_timer -= dt
	status = "%d / %d" % [_sum(contents), CAPACITY]
	if _timer > 0.0 or order.is_empty():
		return
	_timer = OUT_INTERVAL
	var id: StringName = order[0]
	if push(id, front_cell()):
		order.pop_front()
		contents[id] -= 1
		if contents[id] <= 0:
			contents.erase(id)


func interact() -> String:
	var moved := 0
	for id in GameState.inventory.keys():
		if id == &"rock":
			continue
		var n: int = GameState.count(id)
		var fit := _store(id, n)
		if fit > 0:
			GameState.remove_item(id, fit)
			moved += fit
	return "Tipped %d items into the hopper" % moved if moved else "Nothing to tip in (rock stays in your pack)"


func describe() -> String:
	var lines: Array[String] = []
	for id in contents:
		lines.append("%s %d" % [Db.item_name(id), contents[id]])
	return "Hopper  %s\n%s\n[E] tip in ore and goods" % [status, ", ".join(lines)]


func held_items() -> Dictionary:
	return contents.duplicate()


func save_state() -> Dictionary:
	return {"order": Array(order).map(func(s): return String(s))}


func load_state(d: Dictionary) -> void:
	order = id_list_from_json(d.get("order", []))
	contents.clear()
	for id in order:
		_add(contents, id, 1)
