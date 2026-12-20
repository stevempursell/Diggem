class_name LaunchPad
extends Machine
## Takes deliverable goods toward the current containment tier. When the quota
## is met, the rocket launches, the tier goes up and the black hole shrinks.

enum State { LOADING, LAUNCHING, RETURNING }

const LAUNCH_SECONDS := 7.0
const RETURN_SECONDS := 4.0

var state := State.LOADING
var timer := 0.0
## Goods the delivery didn't need, kept so a belt into the pad never jams.
## The player takes them back with [E].
var returns: Array[StringName] = []
const RETURNS_CAP := 60


func accept(it: StringName, _from: Vector2i) -> bool:
	if state == State.LOADING and GameState.load_delivery(it, 1) == 1:
		return true
	if returns.size() < RETURNS_CAP:
		returns.append(it)
		return true
	return false


## Only one pad flies a delivery: the others wait while one is in the air.
func _other_pad_flying() -> bool:
	for m in factory.machines:
		if m != self and m is LaunchPad and m.state != State.LOADING:
			return true
	return false


func tick(dt: float) -> void:
	match state:
		State.LOADING:
			if GameState.delivery_complete() and not _other_pad_flying():
				state = State.LAUNCHING
				timer = 0.0
				GameState.message.emit("Delivery complete. Launching.")
			status = "Loading delivery %d%%" % int(GameState.delivery_progress() * 100)
		State.LAUNCHING:
			timer += dt
			status = "Launching"
			if timer >= LAUNCH_SECONDS:
				GameState.complete_tier()
				state = State.RETURNING
				timer = 0.0
		State.RETURNING:
			timer += dt
			status = "Next rocket landing"
			if timer >= RETURN_SECONDS:
				state = State.LOADING
	spinning = state == State.LAUNCHING


func interact() -> String:
	var took := 0
	while not returns.is_empty() and GameState.pack_space() > 0:
		GameState.add_item(returns.pop_front(), 1)
		took += 1
	if took > 0:
		return "Took back %d goods the delivery didn't need" % took
	if state != State.LOADING:
		return "The pad is busy"
	var loaded := 0
	for id in GameState.inventory.keys():
		var n := GameState.load_delivery(id, GameState.count(id))
		if n > 0:
			GameState.remove_item(id, n)
			loaded += n
	return "Loaded %d goods for the delivery" % loaded if loaded else "Nothing in your pack this delivery needs"


func describe() -> String:
	var need: Array[String] = []
	var req := GameState.current_requirements()
	for id in req:
		need.append("%s %d/%d" % [Db.item_name(id), GameState.delivered.get(id, 0), req[id]])
	var extra := "\n%d unneeded goods waiting. [E] to take them" % returns.size() if not returns.is_empty() else ""
	return "Launch pad  %s\n%s\n[E] load goods%s" % [status, ", ".join(need), extra]


func held_items() -> Dictionary:
	var d := {}
	for id in returns:
		_add(d, id, 1)
	return d


## For the view: 0 on the pad, 1 gone.
func rocket_height() -> float:
	match state:
		State.LAUNCHING:
			var t := clampf((timer - 1.5) / (LAUNCH_SECONDS - 1.5), 0.0, 1.0)
			return t * t
		State.RETURNING:
			return 1.0 - clampf(timer / RETURN_SECONDS, 0.0, 1.0)
	return 0.0


func save_state() -> Dictionary:
	return {"state": state, "timer": timer, "returns": Array(returns).map(func(s): return String(s))}


func load_state(d: Dictionary) -> void:
	state = int(d.get("state", State.LOADING)) as State
	timer = d.get("timer", 0.0)
	returns = id_list_from_json(d.get("returns", []))
