class_name LaunchPad
extends Machine
## Takes deliverable goods toward the current containment tier. When the quota
## is met, the rocket launches, the tier goes up and the black hole shrinks.

enum State { LOADING, LAUNCHING, RETURNING }

const LAUNCH_SECONDS := 7.0
const RETURN_SECONDS := 4.0

var state := State.LOADING
var timer := 0.0


func accept(it: StringName, _from: Vector2i) -> bool:
	if state != State.LOADING:
		return false
	return GameState.load_delivery(it, 1) == 1


func tick(dt: float) -> void:
	match state:
		State.LOADING:
			if GameState.delivery_complete():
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
	return "Launch pad  %s\n%s\n[E] load goods" % [status, ", ".join(need)]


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
	return {"state": state, "timer": timer}


func load_state(d: Dictionary) -> void:
	state = int(d.get("state", State.LOADING)) as State
	timer = d.get("timer", 0.0)
