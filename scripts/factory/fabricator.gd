class_name Fabricator
extends Smelter
## Shapes one ingot type into a part, from data/fabrication. Iron ingots become
## plate or rod (R on the machine switches); copper ingots become wire.
## Same belts-in, front-out rules as the smelter.

var iron_product := &"ferrite_plate"


func recipes() -> Dictionary:
	var out := {}
	for r in Db.fabrications:
		if r.input_id == &"iron_ingot" and r.output_id != iron_product:
			continue
		out[r.input_id] = r
	return out


func uses_fuel() -> bool:
	return false


func alt_interact() -> String:
	var options: Array[StringName] = []
	for r in Db.fabrications:
		if r.input_id == &"iron_ingot":
			options.append(r.output_id)
	iron_product = options[(options.find(iron_product) + 1) % options.size()]
	return "Fabricator now presses iron into %s" % Db.item_name(iron_product).to_lower()


func stat_name() -> String:
	return "parts_made"


func load_word() -> String:
	return "ingots"


func empty_text() -> String:
	return "No ingots to work and nothing ready"


func controls_text() -> String:
	return "Iron becomes %s.  [E] load ingots / take parts  [R] plate or rod" % Db.item_name(iron_product).to_lower()


func save_state() -> Dictionary:
	var d := super()
	d["iron_product"] = String(iron_product)
	return d


func load_state(d: Dictionary) -> void:
	iron_product = StringName(d.get("iron_product", "ferrite_plate"))
	super(d)
