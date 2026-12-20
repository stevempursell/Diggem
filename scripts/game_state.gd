extends Node
## Everything the simulation knows about the player's progress, kept apart from
## any visuals so it can later be saved or shared with a co-op peer.

signal inventory_changed
signal tier_changed(tier: int)
signal delivery_changed
signal message(text: String)

const PACK_CAPACITY := 400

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
	return maxi(0, PACK_CAPACITY - pack_total())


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
	if unlocks:
		text += " Unlocked: " + ", ".join(unlocks)
	message.emit(text)


func hand_tool() -> HandToolDef:
	var best: HandToolDef = Db.hand_tools[0]
	for t in Db.hand_tools:
		if t.unlock_tier <= tier:
			best = t
	return best
