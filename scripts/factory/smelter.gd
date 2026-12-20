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


## Input item id -> RecipeDef. The fabricator overrides this.
func recipes() -> Dictionary:
	return Db.recipes


func accept(it: StringName, from: Vector2i) -> bool:
	if from == front_cell() or not recipes().has(it):
		return false
	if inputs.get(it, 0) >= INPUT_CAP:
		return false
	_add(inputs, it, 1)
	return true


func tick(dt: float) -> void:
	if recipe == null:
		for id in inputs:
			var r: RecipeDef = recipes()[id]
			if inputs[id] >= r.input_count and _sum(outputs) + r.output_count <= OUTPUT_CAP:
				recipe = r
				inputs[id] -= r.input_count
				if inputs[id] <= 0:
					inputs.erase(id)
				progress = 0.0
				break
	spinning = recipe != null
	if recipe:
		progress += dt / recipe.seconds * factory.power_ratio
		status = "Making %s %d%%" % [Db.item_name(recipe.output_id), int(progress * 100)]
		if factory.power_ratio < 0.99:
			status += "  (power %d%%)" % int(factory.power_ratio * 100)
		if progress >= 1.0:
			_add(outputs, recipe.output_id, recipe.output_count)
			GameState.stat(stat_name(), recipe.output_count)
			if recipe.output_id == &"lumen_cell":
				GameState.stat("lumen_made", recipe.output_count)
			for i in recipe.output_count:
				out_order.append(recipe.output_id)
			recipe = null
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
	return "%s  %s\nIn: %s   Out: %s\n%s" % [def.display_name,
		status, ", ".join(ins) if ins else "-", ", ".join(outs) if outs else "-", controls_text()]


func stat_name() -> String:
	return "ingots_made"


func load_word() -> String:
	return "ore"


func empty_text() -> String:
	return "No ore to smelt and nothing ready"


func controls_text() -> String:
	return "[E] load ore / take ingots"


func held_items() -> Dictionary:
	var d := inputs.duplicate()
	for id in outputs:
		_add(d, id, outputs[id])
	return d


func save_state() -> Dictionary:
	return {
		"inputs": ids_to_json(inputs),
		"out_order": Array(out_order).map(func(s): return String(s)),
		"recipe": String(recipe.input_id) if recipe else "",
		"progress": progress,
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


const POWER_KW := 5.0


func power_draw() -> float:
	return POWER_KW if recipe != null else 0.0
