class_name LumenGenerator
extends Machine
## Burns lumen cells for steady power, day or night, storm or calm.
## Feed it cells by conveyor or with E.

const OUTPUT_KW := 24.0
const SECONDS_PER_CELL := 120.0
const CAP := 20

var fuel := 0
var burn := 0.0  # seconds left on the current cell


func accept(it: StringName, _from: Vector2i) -> bool:
	if it != &"lumen_cell" or fuel >= CAP:
		return false
	fuel += 1
	return true


func tick(dt: float) -> void:
	if burn <= 0.0 and fuel > 0 and factory.power_wanted > 0.0:
		fuel -= 1
		burn = SECONDS_PER_CELL
	if burn > 0.0:
		# Burns slower when the grid needs less.
		burn -= dt * clampf(factory.generator_load, 0.15, 1.0)
	spinning = burn > 0.0
	status = "%s   cells %d   %d s left on this one" % ["Running" if spinning else "Idle", fuel, int(maxf(burn, 0.0))]


func power_supply() -> float:
	return OUTPUT_KW if burn > 0.0 else 0.0


func interact() -> String:
	var n := mini(CAP - fuel, GameState.count(&"lumen_cell"))
	if n <= 0:
		return "No lumen cells to load" if fuel < CAP else "The generator is full"
	GameState.remove_item(&"lumen_cell", n)
	fuel += n
	return "Loaded %d lumen cells" % n


func describe() -> String:
	return "Lumen generator  %d kW\n%s\n[E] load lumen cells" % [int(OUTPUT_KW), status]


func held_items() -> Dictionary:
	return {&"lumen_cell": fuel} if fuel > 0 else {}


func save_state() -> Dictionary:
	return {"cells": fuel, "burn": burn}


func load_state(d: Dictionary) -> void:
	fuel = int(d.get("cells", 0))
	burn = d.get("burn", 0.0)
