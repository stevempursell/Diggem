class_name Smelter
extends Machine
## Turns ore into goods using the recipes in data/recipes.
## Input on any side, output through the glowing front.

const INPUT_CAP := 30
const OUTPUT_CAP := 12

var inputs: Dictionary = {}
var outputs: Dictionary = {}
var out_order: Array[StringName] = []
var recipe: RecipeDef
var progress := 0.0
var _out_timer := 0.0
## Cinderite on hand, in smelts: one piece is worth SMELTS_PER_FUEL.
var fuel := 0.0

const FUEL_ID := &"cinderite_ore"
const SMELTS_PER_FUEL := 4.0
const FUEL_CAP := 20.0  # pieces


## The smelter is a burner: it runs on cinderite, not the grid. The
## fabricator, which shares this code, is electric.
func uses_fuel() -> bool:
	return true


## Input item id -> RecipeDef. The fabricator overrides this.
func recipes() -> Dictionary:
	return Db.recipes


func accept(it: StringName, from: Vector3i) -> bool:
	if faces(from, front_cell()):
		return false
	if uses_fuel() and it == FUEL_ID:
		if fuel > (FUEL_CAP - 1.0) * SMELTS_PER_FUEL:
			return false
		fuel += SMELTS_PER_FUEL
		return true
	if not recipes().has(it):
		return false
	if inputs.get(it, 0) >= INPUT_CAP:
		return false
	_add(inputs, it, 1)
	return true


func tick(dt: float) -> void:
	var speed := factory.power_ratio
	if uses_fuel():
		speed = 1.0
	if recipe == null and (not uses_fuel() or fuel >= 1.0):
		for id in inputs:
			var r: RecipeDef = recipes()[id]
			if inputs[id] >= r.input_count and _sum(outputs) + r.output_count <= OUTPUT_CAP:
				recipe = r
				inputs[id] -= r.input_count
				if uses_fuel():
					fuel -= 1.0
				if inputs[id] <= 0:
					inputs.erase(id)
				progress = 0.0
				break
	spinning = recipe != null
	if recipe:
		progress += dt / recipe.seconds * speed
		status = "Making %s %d%%" % [Db.item_name(recipe.output_id), int(progress * 100)]
		if speed < 0.99:
			status += "  (power %d%%)" % int(factory.power_ratio * 100)
		if progress >= 1.0:
			_add(outputs, recipe.output_id, recipe.output_count)
			GameState.stat(stat_name(), recipe.output_count)
			if recipe.output_id == &"lumen_cell":
				GameState.stat("lumen_made", recipe.output_count)
			for i in recipe.output_count:
				out_order.append(recipe.output_id)
			recipe = null
	elif uses_fuel() and fuel < 1.0 and not inputs.is_empty():
		status = "Out of fuel: needs cinderite"
	else:
		status = "Idle"
	_out_timer -= dt
	if _out_timer <= 0.0 and not out_order.is_empty():
		_out_timer = 0.3
		var id: StringName = out_order[0]
		if push(id, front_cell()):
			_take_output(id)


func _take_output(id: StringName) -> void:
	out_order.erase(id)
	outputs[id] -= 1
	if outputs[id] <= 0:
		outputs.erase(id)


func interact() -> String:
	var parts: Array[String] = []
	var took := 0
	for id in outputs.keys():
		var fit := GameState.add_item(id, outputs[id])
		for i in fit:
			_take_output(id)
		took += fit
	if took:
		parts.append("Took %d goods" % took)
	if uses_fuel():
		var want := int((FUEL_CAP * SMELTS_PER_FUEL - fuel) / SMELTS_PER_FUEL)
		var f := mini(want, GameState.count(FUEL_ID))
		if f > 0:
			GameState.remove_item(FUEL_ID, f)
			fuel += f * SMELTS_PER_FUEL
			parts.append("Loaded %d cinderite" % f)
	var loaded := 0
	for id in recipes():
		var room: int = INPUT_CAP - inputs.get(id, 0)
		var n := mini(room, GameState.count(id))
		if n > 0:
			GameState.remove_item(id, n)
			_add(inputs, id, n)
			loaded += n
	if loaded:
		parts.append("Loaded %d %s" % [loaded, load_word()])
	return ". ".join(parts) if parts else empty_text()


func describe() -> String:
	var ins: Array[String] = []
	for id in inputs:
		ins.append("%s %d" % [Db.item_name(id), inputs[id]])
	var outs: Array[String] = []
	for id in outputs:
		outs.append("%s %d" % [Db.item_name(id), outputs[id]])
	var fuel_text := ("   Fuel: %d smelts" % int(fuel)) if uses_fuel() else ""
	return "%s  %s\nIn: %s   Out: %s%s\n%s" % [def.display_name,
		status, ", ".join(ins) if ins else "-", ", ".join(outs) if outs else "-", fuel_text, controls_text()]


func stat_name() -> String:
	return "ingots_made"


func load_word() -> String:
	return "ore"


func empty_text() -> String:
	return "No ore or cinderite to load and nothing ready"


func controls_text() -> String:
	return "[E] load ore and cinderite / take ingots"


func held_items() -> Dictionary:
	var d := inputs.duplicate()
	if int(fuel / SMELTS_PER_FUEL) > 0:
		_add(d, FUEL_ID, int(fuel / SMELTS_PER_FUEL))
	for id in outputs:
		_add(d, id, outputs[id])
	return d


func save_state() -> Dictionary:
	return {
		"inputs": ids_to_json(inputs),
		"out_order": Array(out_order).map(func(s): return String(s)),
		"recipe": String(recipe.input_id) if recipe else "",
		"progress": progress,
		"fuel": fuel,
	}


func load_state(d: Dictionary) -> void:
	inputs = ids_from_json(d.get("inputs", {}))
	out_order = id_list_from_json(d.get("out_order", []))
	outputs.clear()
	for id in out_order:
		_add(outputs, id, 1)
	var r: String = d.get("recipe", "")
	recipe = recipes().get(StringName(r)) if r != "" else null
	progress = d.get("progress", 0.0)
	fuel = d.get("fuel", 0.0)


const POWER_KW := 5.0


func power_draw() -> float:
	return POWER_KW if recipe != null and not uses_fuel() else 0.0
