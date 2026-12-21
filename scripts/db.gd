extends Node
## Loads every data resource under res://data once, so game code looks things
## up by id instead of hard-coding them. Add a .tres file to a folder and it
## shows up in the game.

var items: Dictionary = {}      # StringName -> ItemDef
var ores: Array[OreDef] = []
var recipes: Dictionary = {}    # input item id -> RecipeDef
var machines: Array[MachineDef] = []
var tiers: Array[TierDef] = []
var hand_tools: Array[HandToolDef] = []
var assemblies: Array[AssemblyDef] = []
var fabrications: Array[RecipeDef] = []
var requests: Array[RequestDef] = []


func _init() -> void:
	for r in _load_all("res://data/items"):
		items[r.id] = r
	for r in _load_all("res://data/ores"):
		ores.append(r)
	for r in _load_all("res://data/recipes"):
		recipes[r.input_id] = r
	for r in _load_all("res://data/machines"):
		machines.append(r)
	machines.sort_custom(func(a, b): return a.hotkey_order < b.hotkey_order)
	for r in _load_all("res://data/tiers"):
		tiers.append(r)
	tiers.sort_custom(func(a, b): return a.tier < b.tier)
	for r in _load_all("res://data/fabrication"):
		fabrications.append(r)
	for r in _load_all("res://data/assembly"):
		assemblies.append(r)
	for r in _load_all("res://data/tools"):
		hand_tools.append(r)
	hand_tools.sort_custom(func(a, b): return a.unlock_tier < b.unlock_tier)
	for r in _load_all("res://data/requests"):
		requests.append(r)
	requests.sort_custom(func(a, b): return a.order < b.order)


func _load_all(dir: String) -> Array:
	var out := []
	for file in ResourceLoader.list_directory(dir):
		if file.ends_with(".tres") or file.ends_with(".res"):
			var res := load(dir.path_join(file))
			if res:
				out.append(res)
	return out


func item(id: StringName) -> ItemDef:
	return items.get(id)


func item_name(id: StringName) -> String:
	var it: ItemDef = items.get(id)
	return it.display_name if it else String(id)


func item_color(id: StringName) -> Color:
	var it: ItemDef = items.get(id)
	return it.color if it else Color.MAGENTA


func machine(id: StringName) -> MachineDef:
	for m in machines:
		if m.id == id:
			return m
	return null


## The tier the player is working toward right now. Past the last file the
## final tier repeats with larger numbers, so deliveries never stop growing.
func tier_requirements(tier_index: int) -> Dictionary:
	if tier_index < tiers.size():
		return tiers[tier_index].requirements
	var last: TierDef = tiers[-1]
	var scale := pow(1.5, tier_index - tiers.size() + 1)
	var req := {}
	for k in last.requirements:
		req[k] = int(ceil(last.requirements[k] * scale))
	return req


func tier_shrink(tier_index: int) -> float:
	return tiers[mini(tier_index, tiers.size() - 1)].shrink
