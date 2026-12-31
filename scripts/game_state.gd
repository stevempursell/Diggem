extends Node
## Everything the simulation knows about the player's progress, kept apart from
## any visuals so it can later be saved or shared with a co-op peer.

signal inventory_changed
signal tier_changed(tier: int)
signal delivery_changed
signal message(text: String)
## Lattice Control, the only voice in the game.
signal radio(text: String)
## Ore dug by hand just went into the pack (for the HUD's running tally).
signal picked_up(id: StringName, n: int)

## The suit grows with each tier: bigger pack, more power.
func pack_capacity() -> int:
	return 400 + 100 * tier + pack_bonus


## Extra pack space found in supply pods.
var pack_bonus := 0
## Field requests handed in, and what they earned.
var requests_done: Array[StringName] = []
var suit_bonus := 0.0
var drill_bonus := 0.0
var _request_announced: StringName = &""
var _request_check := 0.0


## The open field request, or null.
func current_request() -> RequestDef:
	for r in Db.requests:
		if not requests_done.has(r.id):
			return r if r.min_tier <= tier else null
	return null


func drill_multiplier() -> float:
	return 1.0 + drill_bonus


func base_suit_power() -> float:
	return 100.0 + 20.0 * tier + suit_bonus


## Hands in the open request from the pack if it can. Returns what to show.
func hand_in_request() -> String:
	var r := current_request()
	if r == null:
		return ""
	var short: Array[String] = []
	for id in r.items:
		if count(id) < int(r.items[id]):
			short.append("%d %s" % [int(r.items[id]) - count(id), Db.item_name(id)])
	if not short.is_empty():
		return "Request needs %s more." % ", ".join(short)
	for id in r.items:
		remove_item(id, int(r.items[id]))
	requests_done.append(r.id)
	var got := ""
	match r.reward:
		&"pack":
			pack_bonus += int(r.amount)
			got = "+%d pack space" % int(r.amount)
		&"suit":
			suit_bonus += r.amount
			max_suit_power = base_suit_power()
			suit_power = max_suit_power
			got = "+%d suit power" % int(r.amount)
		&"drill":
			drill_bonus += r.amount
			got = "drill cuts %d%% faster" % int(round(r.amount * 100.0))
	stat("requests")
	radio.emit("Got it, Breaker. That helps more than you know. Upgrade's on its way down: %s." % got)
	return "Request done: " + got
## Machines whose work order has been paid.
var orders_paid: Array[StringName] = []


func is_unlocked(def: MachineDef) -> bool:
	return def.unlock_tier <= tier and (def.work_order.is_empty() or orders_paid.has(def.id))


## Pays `def`'s work order from the pack. Returns a line for the HUD.
func pay_order(def: MachineDef) -> String:
	if is_unlocked(def):
		return "%s is already unlocked" % def.display_name
	if def.unlock_tier > tier:
		return "%s's work order opens at containment tier %d" % [def.display_name, def.unlock_tier]
	if not can_afford(def.work_order):
		return "Work order for %s needs %s" % [def.display_name, cost_text(def.work_order)]
	for id in def.work_order:
		remove_item(id, def.work_order[id])
	orders_paid.append(def.id)
	stat("orders_paid")
	return "Work order paid. %s unlocked." % def.display_name


func cost_text(cost: Dictionary) -> String:
	var parts: Array[String] = []
	for id in cost:
		parts.append("%d/%d %s" % [count(id), cost[id], Db.item_name(id).to_lower()])
	return ", ".join(parts)

var inventory: Dictionary = {}   # item id -> count (never rock: that is rubble)
## Rubble (waste rock) in the drill's canister, in m3. Kept apart from the
## pack, and lost when the canister is full, as in the design doc.
var rubble := 0


func rubble_capacity() -> int:
	return 60 + 20 * tier
## Tiers completed so far. The player is working toward tier `tier + 1`.
var tier := 0
## Goods loaded toward the current tier.
var delivered: Dictionary = {}
var suit_power := 100.0
var max_suit_power := 100.0
## Cubic metres of planet removed by the player and their machines.
var terrain_consumed := 0.0
## How hard the Hollow is pulling on Brink, 0..100. Rises 1 point every 3
## minutes, falls 10 with every launch. Sets how often storms, quakes and
## ejecta come. The Hollow's size in the sky is drawn from it.
var strain := 20.0
const STRAIN_PER_SECOND := 1.0 / 180.0
const STRAIN_PER_LAUNCH := 10.0
var _strain_warned := false
## Black hole size for the sky, from Strain.
var black_hole_size := 1.0
var play_time := 0.0
## Running counts the guided objectives read: ore_dug, goods_made, machine_fed, lumen_made.
var stats: Dictionary = {}


func stat(key: String, n := 1) -> void:
	stats[key] = stats.get(key, 0) + n


func _process(delta: float) -> void:
	play_time += delta
	strain = minf(100.0, strain + delta * STRAIN_PER_SECOND)
	black_hole_size = 0.7 + strain / 100.0 * 0.8
	if strain > 75.0 and not _strain_warned:
		_strain_warned = true
		radio.emit("Strain's past seventy-five, Breaker. The hole is pulling hard. We need cargo.")
	elif strain < 60.0:
		_strain_warned = false
	# Control opens the next field request a little after the last one closes
	# or a tier is reached, so it doesn't talk over the launch.
	var open := current_request()
	var open_id: StringName = open.id if open else &""
	if open_id != _request_announced:
		_request_check += delta
		if _request_check > 25.0:
			_request_check = 0.0
			_request_announced = open_id
			if open:
				radio.emit(open.radio)
	else:
		_request_check = 0.0


## Strain as 0..1.
func strain01() -> float:
	return strain / 100.0


func count(id: StringName) -> int:
	if id == &"rock":
		return rubble
	return inventory.get(id, 0)


func pack_total() -> int:
	var t := 0
	for k in inventory:
		t += inventory[k]
	return t


func pack_space() -> int:
	return maxi(0, pack_capacity() - pack_total())


## Adds up to `n` items and returns how many fitted. Rock goes to the
## canister, where any overflow is simply dropped.
func add_item(id: StringName, n: int) -> int:
	if id == &"rock":
		var room := maxi(0, rubble_capacity() - rubble)
		rubble += mini(n, room)
		inventory_changed.emit()
		return n
	var fit := mini(n, pack_space())
	if fit > 0:
		inventory[id] = count(id) + fit
		inventory_changed.emit()
	return fit


func remove_item(id: StringName, n: int) -> bool:
	if count(id) < n:
		return false
	if id == &"rock":
		rubble -= n
		inventory_changed.emit()
		return true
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


## Every rocket that leaves eases Strain, whatever it carries.
func rocket_launched() -> void:
	strain = maxf(0.0, strain - STRAIN_PER_LAUNCH)
	stat("launches")


## Called when a launch completes the contract.
func complete_tier() -> void:
	tier += 1
	max_suit_power = base_suit_power()
	delivered.clear()
	tier_changed.emit(tier)
	delivery_changed.emit()
	var unlocks: Array[String] = []
	for m in Db.machines:
		if m.unlock_tier == tier:
			unlocks.append(m.display_name + (" (work order)" if not m.work_order.is_empty() else ""))
	for t in Db.hand_tools:
		if t.unlock_tier == tier:
			unlocks.append(t.display_name + " (work order)")
	var text := "Containment tier %d reached." % tier
	unlocks.append("+100 pack space, +20 suit power")
	text += " Unlocked: " + ", ".join(unlocks)
	message.emit(text)


## The best drill the player has had sent down.
func hand_tool() -> HandToolDef:
	var best: HandToolDef = Db.hand_tools[0]
	for t in Db.hand_tools:
		if t.work_order.is_empty() or orders_paid.has(t.id):
			best = t
	return best


## The next drill up, which the factory has to pay for, or null.
func next_hand_tool() -> HandToolDef:
	var i := Db.hand_tools.find(hand_tool())
	return Db.hand_tools[i + 1] if i + 1 < Db.hand_tools.size() else null


## Pays the work order for the next drill. Returns a line for the HUD.
func order_drill() -> String:
	var t := next_hand_tool()
	if t == null:
		return "You already have the best drill"
	if t.unlock_tier > tier:
		return "The %s's work order opens at containment tier %d" % [t.display_name, t.unlock_tier]
	if not can_afford(t.work_order):
		return "The %s needs %s" % [t.display_name, cost_text(t.work_order)]
	for id in t.work_order:
		remove_item(id, t.work_order[id])
	orders_paid.append(t.id)
	stat("orders_paid")
	return "Work order paid. The %s is on its way down: it cuts hardness %d rock, down to %s." % [
		t.display_name, t.hardness, depth_text(t.hardness)]


## How deep a drill of `hardness` can go, in words.
func depth_text(hardness: int) -> String:
	if hardness - 1 < Geology.HARD_Y.size():
		return "%d m below the landing site" % int(-Geology.HARD_Y[hardness - 1])
	return "any depth"


## Back to a fresh landing.
func reset() -> void:
	inventory.clear()
	rubble = 0
	tier = 0
	max_suit_power = 100.0
	delivered.clear()
	suit_power = max_suit_power
	terrain_consumed = 0.0
	strain = 20.0
	pack_bonus = 0
	requests_done.clear()
	suit_bonus = 0.0
	drill_bonus = 0.0
	_request_announced = &""
	orders_paid.clear()
	black_hole_size = 1.0
	play_time = 0.0
	stats.clear()
	inventory_changed.emit()
	delivery_changed.emit()


func save_state() -> Dictionary:
	return {
		"inventory": Machine.ids_to_json(inventory),
		"rubble": rubble,
		"tier": tier,
		"delivered": Machine.ids_to_json(delivered),
		"suit_power": suit_power,
		"terrain_consumed": terrain_consumed,
		"strain": strain,
		"pack_bonus": pack_bonus,
		"orders_paid": Array(orders_paid).map(func(s): return String(s)),
		"requests_done": Array(requests_done).map(func(s): return String(s)),
		"suit_bonus": suit_bonus,
		"drill_bonus": drill_bonus,
		"play_time": play_time,
		"stats": stats,
		"drill_orders": true,
	}


func load_state(d: Dictionary) -> void:
	inventory = Machine.ids_from_json(d.get("inventory", {}))
	tier = int(d.get("tier", 0))
	# Older saves kept rock in the pack.
	rubble = mini(int(d.get("rubble", 0)) + int(inventory.get(&"rock", 0)), rubble_capacity())
	inventory.erase(&"rock")
	requests_done.clear()
	for s in d.get("requests_done", []):
		requests_done.append(StringName(s))
	suit_bonus = float(d.get("suit_bonus", 0.0))
	drill_bonus = float(d.get("drill_bonus", 0.0))
	max_suit_power = base_suit_power()
	var open := current_request()
	_request_announced = open.id if open else &""
	delivered = Machine.ids_from_json(d.get("delivered", {}))
	suit_power = d.get("suit_power", max_suit_power)
	terrain_consumed = d.get("terrain_consumed", 0.0)
	strain = d.get("strain", 20.0)
	pack_bonus = int(d.get("pack_bonus", 0))
	orders_paid.clear()
	for s in d.get("orders_paid", []):
		orders_paid.append(StringName(s))
	if not d.has("drill_orders"):
		# Saves from before drills were work orders had them by tier.
		for pair in [[&"hand_drill_mk2", 1], [&"hand_drill_mk3", 2], [&"hand_drill_mk4", 4]]:
			if tier >= pair[1] and not orders_paid.has(pair[0]):
				orders_paid.append(pair[0])
	play_time = d.get("play_time", 0.0)
	stats = d.get("stats", {})
	inventory_changed.emit()
	delivery_changed.emit()
	tier_changed.emit(tier)
