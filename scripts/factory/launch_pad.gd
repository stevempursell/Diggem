class_name LaunchPad
extends Machine
## Loads goods for the current contract onto its rocket. A rocket flies when it
## holds CARGO_CAP items, or when its load finishes the contract. Every launch
## eases Strain; the launch that completes the contract raises the tier.

enum State { LOADING, LAUNCHING, RETURNING }

const LAUNCH_SECONDS := 7.0
const RETURN_SECONDS := 4.0

const CARGO_CAP := 250

var state := State.LOADING
var timer := 0.0
## Items on the rocket now, already counted toward the contract.
var cargo := 0
## Goods the delivery didn't need, kept so a belt into the pad never jams.
## The player takes them back with [E].
var returns: Array[StringName] = []
const RETURNS_CAP := 60


func accept(it: StringName, _from: Vector3i) -> bool:
	if GameState.delivery_need(it) > 0:
		# Wanted, but the rocket is away or full: hold the belt until it's back.
		if state != State.LOADING or cargo >= CARGO_CAP:
			return false
		if GameState.load_delivery(it, 1) == 1:
			cargo += 1
			return true
		return false
	if returns.size() < RETURNS_CAP:
		returns.append(it)
		return true
	return false




func tick(dt: float) -> void:
	match state:
		State.LOADING:
			var ready := cargo > 0 and (cargo >= CARGO_CAP or GameState.delivery_complete())
			if ready and storm_hold():
				# Ion storms ground the rocket; it waits, loaded, for clear sky.
				if not _held:
					_held = true
					GameState.message.emit("Rocket loaded, but grounded by the ion storm. It launches when the sky clears.")
				status = "Grounded by the storm   rocket %d/%d" % [cargo, CARGO_CAP]
				return
			if ready:
				_held = false
				state = State.LAUNCHING
				timer = 0.0
				GameState.message.emit("Launching %d items to the Lattice." % cargo)
			status = "Rocket %d/%d   contract %d%%" % [cargo, CARGO_CAP, int(GameState.delivery_progress() * 100)]
		State.LAUNCHING:
			timer += dt
			status = "Launching"
			if timer >= LAUNCH_SECONDS:
				cargo = 0
				GameState.rocket_launched()
				# Only the launch that finds the contract complete raises the
				# tier; after it the contract resets, so a second pad can't.
				if GameState.delivery_complete():
					GameState.complete_tier()
				state = State.RETURNING
				timer = 0.0
		State.RETURNING:
			timer += dt
			status = "Next rocket landing"
			if timer >= RETURN_SECONDS:
				state = State.LOADING
	spinning = state == State.LAUNCHING


var _held := false


## True while an ion storm (or its warning) keeps rockets on the pad.
func storm_hold() -> bool:
	var h: Hazards = factory.clock.hazards if factory.clock else null
	return h != null and h.phase in [Hazards.Phase.WARNING, Hazards.Phase.STORM]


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
		var n := GameState.load_delivery(id, mini(GameState.count(id), CARGO_CAP - cargo))
		if n > 0:
			GameState.remove_item(id, n)
			cargo += n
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
	return {"state": state, "timer": timer, "cargo": cargo, "returns": Array(returns).map(func(s): return String(s))}


func load_state(d: Dictionary) -> void:
	state = int(d.get("state", State.LOADING)) as State
	timer = d.get("timer", 0.0)
	cargo = int(d.get("cargo", 0))
	returns = id_list_from_json(d.get("returns", []))
