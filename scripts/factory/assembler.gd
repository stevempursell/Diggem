class_name Assembler
extends Machine
## Builds parts that need several kinds of input, from data/assembly.
## Input on any side, output through the front. Runs on site power.

const INPUT_CAP := 20
const OUTPUT_CAP := 6
const POWER_KW := 10.0

var inputs: Dictionary = {}
var outputs: Dictionary = {}
var job: AssemblyDef
var progress := 0.0
var _out_timer := 0.0
## R on the assembler pins it to one part; null builds whatever it can.
var pinned: AssemblyDef


func _plans() -> Array[AssemblyDef]:
	if pinned:
		return [pinned]
	return Db.assemblies


func _wants(it: StringName) -> bool:
	for a in _plans():
		if a.inputs.has(it):
			return true
	return false


static func _recipe_text(a: AssemblyDef) -> String:
	var parts: Array[String] = []
	for id in a.inputs:
		parts.append("%d %s" % [a.inputs[id], Db.item_name(id).to_lower()])
	return ", ".join(parts)


func alt_interact() -> String:
	var i := Db.assemblies.find(pinned) if pinned else -1
	i += 1
	pinned = Db.assemblies[i] if i < Db.assemblies.size() else null
	if pinned == null:
		return "Assembler builds whatever it has the parts for"
	return "Assembler now only builds %s (%s)" % [Db.item_name(pinned.output_id).to_lower(), _recipe_text(pinned)]


func accept(it: StringName, from: Vector3i) -> bool:
	if faces(from, front_cell()) or not _wants(it) or inputs.get(it, 0) >= INPUT_CAP:
		return false
	_add(inputs, it, 1)
	return true


func _can_start(a: AssemblyDef) -> bool:
	if _sum(outputs) + a.output_count > OUTPUT_CAP:
		return false
	for id in a.inputs:
		if inputs.get(id, 0) < a.inputs[id]:
			return false
	return true


func tick(dt: float) -> void:
	if job == null:
		for a in _plans():
			if _can_start(a):
				job = a
				for id in a.inputs:
					inputs[id] -= a.inputs[id]
					if inputs[id] <= 0:
						inputs.erase(id)
				progress = 0.0
				break
	spinning = job != null and factory.power_ratio > 0.05
	if job:
		progress += dt / job.seconds * factory.power_ratio
		status = "Building %s %d%%" % [Db.item_name(job.output_id), int(progress * 100)]
		if factory.power_ratio < 0.99:
			status += "  (power %d%%)" % int(factory.power_ratio * 100)
		if progress >= 1.0:
			_add(outputs, job.output_id, job.output_count)
			GameState.stat("assembled", job.output_count)
			job = null
	else:
		status = "Waiting for parts" if not inputs.is_empty() else "Idle"
	_out_timer -= dt
	if _out_timer <= 0.0 and not outputs.is_empty():
		_out_timer = 0.4
		var id: StringName = outputs.keys()[0]
		if push(id, front_cell()):
			_take(id, 1)


func _take(id: StringName, n: int) -> void:
	outputs[id] -= n
	if outputs[id] <= 0:
		outputs.erase(id)


func interact() -> String:
	var parts: Array[String] = []
	var took := 0
	var just_made := outputs.keys()
	for id in outputs.keys():
		var fit := GameState.add_item(id, outputs[id])
		_take(id, fit)
		took += fit
	if took:
		parts.append("Took %d %s" % [took, "part" if took == 1 else "parts"])
	var loaded := 0
	for a in _plans():
		for id in a.inputs:
			# Don't feed back what was just taken out (struts for emitters).
			if pinned == null and id in just_made:
				continue
			var n := mini(INPUT_CAP - inputs.get(id, 0), GameState.count(id))
			if n > 0:
				GameState.remove_item(id, n)
				_add(inputs, id, n)
				loaded += n
	if loaded:
		parts.append("Loaded %d parts" % loaded)
	return ". ".join(parts) if parts else ("Needs " + _recipe_text(pinned)) if pinned else "Load parts for any assembly: braces, circuits, relay units, struts or emitters. [R] picks one"


func describe() -> String:
	var ins: Array[String] = []
	for id in inputs:
		ins.append("%s %d" % [Db.item_name(id), inputs[id]])
	var outs: Array[String] = []
	for id in outputs:
		outs.append("%s %d" % [Db.item_name(id), outputs[id]])
	var plan := ("Builds " + Db.item_name(pinned.output_id) + ": " + _recipe_text(pinned)) if pinned else "Builds anything it has parts for"
	return "Assembler  %s\n%s\nIn: %s   Out: %s\n[E] load parts / take what it made  [R] pick what it builds" % [
		status, plan, ", ".join(ins) if ins else "-", ", ".join(outs) if outs else "-"]


func held_items() -> Dictionary:
	var d := inputs.duplicate()
	for id in outputs:
		_add(d, id, outputs[id])
	return d


func power_draw() -> float:
	return POWER_KW if job != null else 0.0


func save_state() -> Dictionary:
	return {
		"inputs": ids_to_json(inputs),
		"outputs": ids_to_json(outputs),
		"job": String(job.id) if job else "",
		"progress": progress,
		"pinned": String(pinned.id) if pinned else "",
	}


func load_state(d: Dictionary) -> void:
	inputs = ids_from_json(d.get("inputs", {}))
	outputs = ids_from_json(d.get("outputs", {}))
	job = null
	for a in Db.assemblies:
		if String(a.id) == d.get("job", ""):
			job = a
	progress = d.get("progress", 0.0)
	pinned = null
	for a in Db.assemblies:
		if String(a.id) == d.get("pinned", ""):
			pinned = a
