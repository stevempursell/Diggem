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


func _wants(it: StringName) -> bool:
	for a in Db.assemblies:
		if a.inputs.has(it):
			return true
	return false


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
		for a in Db.assemblies:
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
	for id in outputs.keys():
		var fit := GameState.add_item(id, outputs[id])
		_take(id, fit)
		took += fit
	if took:
		parts.append("Took %d %s" % [took, "part" if took == 1 else "parts"])
	var loaded := 0
	for a in Db.assemblies:
		for id in a.inputs:
			var n := mini(INPUT_CAP - inputs.get(id, 0), GameState.count(id))
			if n > 0:
				GameState.remove_item(id, n)
				_add(inputs, id, n)
				loaded += n
	if loaded:
		parts.append("Loaded %d parts" % loaded)
	return ". ".join(parts) if parts else "Needs plate and rod for field braces, or a brace, wire and a lumen cell for a relay unit"


func describe() -> String:
	var ins: Array[String] = []
	for a in Db.assemblies:
		for id in a.inputs:
			ins.append("%s %d/%d" % [Db.item_name(id), inputs.get(id, 0), a.inputs[id]])
	var outs: Array[String] = []
	for id in outputs:
		outs.append("%s %d" % [Db.item_name(id), outputs[id]])
	return "Assembler  %s\nIn: %s   Out: %s\n[E] load parts / take what it made" % [
		status, ", ".join(ins), ", ".join(outs) if outs else "-"]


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
	}


func load_state(d: Dictionary) -> void:
	inputs = ids_from_json(d.get("inputs", {}))
	outputs = ids_from_json(d.get("outputs", {}))
	job = null
	for a in Db.assemblies:
		if String(a.id) == d.get("job", ""):
			job = a
	progress = d.get("progress", 0.0)
