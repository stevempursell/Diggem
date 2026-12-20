class_name Objectives
extends Node
## A short chain of next steps that teaches the loop in the first hour, then
## leaves the player to it. Each step is checked against the game state; none
## of them is required, and finishing one early just skips it.

signal step_changed(text: String)

var factory: Factory
var index := 0
var _check_timer := 0.0

var steps: Array[Dictionary] = [
	{"text": "Press Q to scan. Ore hidden in the rock nearby lights up through the ground.",
		"done": func(): return GameState.stats.get("scans", 0) >= 1 or GameState.stats.get("ore_dug", 0) >= 6},
	{"text": "Dig into a coloured band with the hand drill. Yellow is ferrite ore.",
		"done": func(): return GameState.stats.get("ore_dug", 0) >= 6},
	{"text": "Build a smelter: press 3, scroll to Smelter, place it on level ground.",
		"done": func(): return _has(Smelter)},
	{"text": "Press E on the smelter to load ore, then E again to take the ferrite plates.",
		"done": func(): return GameState.stats.get("goods_made", 0) >= 2},
	{"text": "Load 10 ferrite plates onto the launch pad with E to send the first delivery.",
		"done": func(): return GameState.tier >= 1},
	{"text": "Build a drill rig facing a rock face. It sends ore out of its back.",
		"done": func(): return _has(DrillRig)},
	{"text": "Run conveyors from the back of the drill rig into the smelter.",
		"done": func(): return GameState.stats.get("machine_fed", 0) >= 3},
	{"text": "Build a solar array. Drills and smelters need power beyond the lander's 6 kW.",
		"done": func(): return _has(SolarArray)},
	{"text": "Build a battery so the site keeps running through the night.",
		"done": func(): return _has(Battery)},
	{"text": "Deliver plates and copper coil (from teal malachite) to reach tier 2.",
		"done": func(): return GameState.tier >= 2},
	{"text": "Dig deeper than 12 m for violet lumenite and smelt it into lumen cells.",
		"done": func(): return GameState.stats.get("lumen_made", 0) >= 1},
	{"text": "Reach containment tier 3. Lumen generators burn cells for power day and night.",
		"done": func(): return GameState.tier >= 3},
	{"text": "Build an assembler. It combines plate, coil and a lumen cell into a containment core.",
		"done": func(): return _has(Assembler)},
	{"text": "Make containment cores and deliver them to reach tier 4.",
		"done": func(): return GameState.tier >= 4},
	{"text": "Keep launching to hold Strain down. Watch the compass for anything that falls out of the Hollow.",
		"done": func(): return false},
]


func _has(kind: GDScript) -> bool:
	for m in factory.machines:
		if is_instance_of(m, kind):
			return true
	return false


func current() -> String:
	return steps[mini(index, steps.size() - 1)].text


func _process(delta: float) -> void:
	_check_timer -= delta
	if _check_timer > 0.0:
		return
	_check_timer = 0.5
	var moved := false
	while index < steps.size() - 1 and steps[index].done.call():
		index += 1
		moved = true
	if moved:
		Sfx.play("message", -4.0, 1.2)
		step_changed.emit(current())


func save_state() -> Dictionary:
	return {"index": index}


func load_state(d: Dictionary) -> void:
	index = clampi(int(d.get("index", 0)), 0, steps.size() - 1)
