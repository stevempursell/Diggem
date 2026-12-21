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
	{"text": "Drill the rock under a cluster of crystals. Orange is ferrite, teal is cuprite, green is cinderite, your fuel.",
		"done": func(): return GameState.stats.get("ore_dug", 0) >= 6},
	{"text": "Dig 20 cinderite. Everything you build at first burns it.",
		"done": func(): return GameState.count(&"cinderite_ore") >= 20 or GameState.stats.get("ingots_made", 0) >= 2},
	{"text": "Build a smelter: press 3, scroll to Smelter, place it on level ground.",
		"done": func(): return _has(Smelter)},
	{"text": "Press E on the smelter to load ore and cinderite, then E again to take the ingots. One cinderite smelts four.",
		"done": func(): return GameState.stats.get("ingots_made", 0) >= 2},
	{"text": "Build a fabricator. It turns iron ingots into plate or rod, and copper into wire.",
		"done": func(): return _has(Fabricator)},
	{"text": "The fabricator crawls on the lander's power. Build a burner generator and feed it cinderite with E.",
		"done": func(): return _has(BurnerGenerator)},
	{"text": "Make iron plate and copper wire at the fabricator. R on it switches plate and rod.",
		"done": func(): return GameState.stats.get("parts_made", 0) >= 4},
	{"text": "Add smelters to keep up, and keep them and the generator fuelled. The first delivery is 100 iron plate and 100 copper wire.",
		"done": func(): return GameState.delivery_progress() >= 0.4 or GameState.tier >= 1},
	{"text": "Load the plate and wire onto the launch pad with E to send the first delivery.",
		"done": func(): return GameState.tier >= 1},
	{"text": "Work orders unlock machines. Pick the drill rig in the build menu, stand by the lander and press U.",
		"done": func(): return GameState.orders_paid.has(&"drill_rig")},
	{"text": "Build the drill rig facing a rock face. It sends ore out of its back.",
		"done": func(): return _has(DrillRig)},
	{"text": "Run conveyors from the drill rig through a smelter and a fabricator.",
		"done": func(): return GameState.stats.get("machine_fed", 0) >= 3},
	{"text": "Pay for and build a solar array. It runs the site by day without burning cinderite.",
		"done": func(): return _has(SolarArray)},
	{"text": "Unlock and build an assembler. It makes field braces from 2 plate and 2 rod.",
		"done": func(): return _has(Assembler)},
	{"text": "Deliver field braces to reach tier 2; the panel above shows how many. Control's field requests pay for hand work while the belts run.",
		"done": func(): return GameState.tier >= 2},
	{"text": "Build a battery so the site keeps running through the night.",
		"done": func(): return _has(Battery)},
	{"text": "Dig deeper than 12 m for violet lumenite and smelt it into lumen cells.",
		"done": func(): return GameState.stats.get("lumen_made", 0) >= 1},
	{"text": "Reach containment tier 3. Lumen generators burn cells for power day and night.",
		"done": func(): return GameState.tier >= 3},
	{"text": "Assemble relay units from a field brace, 4 wire and a lumen cell, and deliver them for tier 4.",
		"done": func(): return GameState.tier >= 4},
	{"text": "Keep launching to hold Strain down. Watch the compass for anything that falls out of the black hole.",
		"done": func(): return false},
]


func _has(kind: GDScript) -> bool:
	for m in factory.machines:
		if m.get_script() == kind:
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
