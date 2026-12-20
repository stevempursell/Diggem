extends Node
## Everything the simulation knows about the player's progress, kept apart from
## any visuals so it can later be saved or shared with a co-op peer.

signal inventory_changed
signal tier_changed(tier: int)
signal delivery_changed
signal message(text: String)

## The suit grows with each tier: bigger pack, more power.
func pack_capacity() -> int:
	return 400 + 100 * tier

var inventory: Dictionary = {}   # item id -> count
## Tiers completed so far. The player is working toward tier `tier + 1`.
var tier := 0
## Goods loaded toward the current tier.
var delivered: Dictionary = {}
var suit_power := 100.0
var max_suit_power := 100.0
## Cubic metres of planet removed by the player and their machines.
var terrain_consumed := 0.0
## Black hole size, where 1.0 is its size at landing. Grows slowly, shrinks with deliveries.
var black_hole_size := 1.0
var play_time := 0.0
## Running counts the guided objectives read: ore_dug, goods_made, machine_fed, lumen_made.
var stats: Dictionary = {}


func stat(key: String, n := 1) -> void:
	stats[key] = stats.get(key, 0) + n


func _process(delta: float) -> void:
	play_time += delta
	# Growth slows down the bigger it gets, so it never runs away.
	black_hole_size += delta * 0.0025 / black_hole_size


func count(id: StringName) -> int:
	return inventory.get(id, 0)


func pack_total() -> int:
	var t := 0
	for k in inventory:
		t += inventory[k]
	return t


func pack_space() -> int:
	return maxi(0, pack_capacity() - pack_total())


## Adds up to `n` items and returns how many fitted.
func add_item(id: StringName, n: int) -> int:
	var fit := mini(n, pack_space())
	if fit > 0:
		inventory[id] = count(id) + fit
		inventory_changed.emit()
	return fit


func remove_item(id: StringName, n: int) -> bool:
	if count(id) < n:
		return false
	inventory[id] = count(id) - n
	if inventory[id] == 0:
		inventory.erase(id)
	inventory_changed.emit()
	return true


func can_afford(cost: Dictionary) -> bool:
	for id in cost:
		if count(id) < cost[id]:
			return false
	return true


func pay(cost: Dictionary) -> bool:
	if not can_afford(cost):
		return false
	for id in cost:
		remove_item(id, cost[id])
	return true


func current_requirements() -> Dictionary:
	return Db.tier_requirements(tier)


## How many more of `id` the current delivery still needs.
func delivery_need(id: StringName) -> int:
	return maxi(0, current_requirements().get(id, 0) - delivered.get(id, 0))


func load_delivery(id: StringName, n: int) -> int:
	var take := mini(n, delivery_need(id))
	if take > 0:
		delivered[id] = delivered.get(id, 0) + take
		delivery_changed.emit()
	return take


func delivery_complete() -> bool:
	var req := current_requirements()
	for id in req:
		if delivered.get(id, 0) < req[id]:
			return false
	return true


func delivery_progress() -> float:
	var req := current_requirements()
	var need := 0
	var have := 0
	for id in req:
		need += req[id]
		have += mini(delivered.get(id, 0), req[id])
	return float(have) / maxf(1.0, need)


## Called by a launch pad when its rocket leaves.
func complete_tier() -> void:
	black_hole_size = maxf(0.4, black_hole_size * (1.0 - Db.tier_shrink(tier)))
	tier += 1
	max_suit_power = 100.0 + 20.0 * tier
	delivered.clear()
	tier_changed.emit(tier)
	delivery_changed.emit()
	var unlocks: Array[String] = []
	for m in Db.machines:
		if m.unlock_tier == tier:
			unlocks.append(m.display_name)
	for t in Db.hand_tools:
		if t.unlock_tier == tier:
			unlocks.append(t.display_name)
	var text := "Containment tier %d reached." % tier
	unlocks.append("+100 pack space, +20 suit power")
	text += " Unlocked: " + ", ".join(unlocks)
	message.emit(text)


func hand_tool() -> HandToolDef:
	var best: HandToolDef = Db.hand_tools[0]
	for t in Db.hand_tools:
		if t.unlock_tier <= tier:
			best = t
	return best


## Back to a fresh landing.
func reset() -> void:
	inventory.clear()
	tier = 0
	max_suit_power = 100.0
	delivered.clear()
	suit_power = max_suit_power
	terrain_consumed = 0.0
	black_hole_size = 1.0
	play_time = 0.0
	stats.clear()
	inventory_changed.emit()
	delivery_changed.emit()


func save_state() -> Dictionary:
	return {
		"inventory": Machine.ids_to_json(inventory),
		"tier": tier,
		"delivered": Machine.ids_to_json(delivered),
		"suit_power": suit_power,
		"terrain_consumed": terrain_consumed,
		"black_hole_size": black_hole_size,
		"play_time": play_time,
		"stats": stats,
	}


func load_state(d: Dictionary) -> void:
	inventory = Machine.ids_from_json(d.get("inventory", {}))
	tier = int(d.get("tier", 0))
	max_suit_power = 100.0 + 20.0 * tier
	delivered = Machine.ids_from_json(d.get("delivered", {}))
	suit_power = d.get("suit_power", max_suit_power)
	terrain_consumed = d.get("terrain_consumed", 0.0)
	black_hole_size = d.get("black_hole_size", 1.0)
	play_time = d.get("play_time", 0.0)
	stats = d.get("stats", {})
	inventory_changed.emit()
	delivery_changed.emit()
	tier_changed.emit(tier)
