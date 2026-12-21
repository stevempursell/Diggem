class_name LumenGenerator
extends Machine
## Burns lumen cells for steady power, day or night, storm or calm.
## Feed it cells by conveyor or with E.

const OUTPUT_KW := 24.0
const SECONDS_PER_CELL := 120.0
const CAP := 20

var fuel := 0


func fuel_id() -> StringName:
	return &"lumen_cell"


func output_kw() -> float:
	return OUTPUT_KW


func seconds_per_fuel() -> float:
	return SECONDS_PER_CELL


func title() -> String:
	return "Lumen generator"

var burn := 0.0  # seconds left on the current cell


func accept(it: StringName, _from: Vector2i) -> bool:
	if it != fuel_id() or fuel >= CAP:
		return false
	fuel += 1
	return true


func tick(dt: float) -> void:
	if burn <= 0.0 and fuel > 0 and factory.power_wanted > 0.0:
		fuel -= 1
		burn = seconds_per_fuel()
	if burn > 0.0:
		# Burns slower when the grid needs less.
		burn -= dt * clampf(factory.generator_load, 0.15, 1.0)
	spinning = burn > 0.0
	status = "%s   fuel %d   %d s left on this one" % ["Running" if spinning else ("Idle" if fuel > 0 else "Out of fuel"), fuel, int(maxf(burn, 0.0))]


func power_supply() -> float:
	return output_kw() if burn > 0.0 else 0.0


func interact() -> String:
	var n := mini(CAP - fuel, GameState.count(fuel_id()))
	if n <= 0:
		return ("No %s to load" % Db.item_name(fuel_id()).to_lower()) if fuel < CAP else "The generator is full"
	GameState.remove_item(fuel_id(), n)
	fuel += n
	return "Loaded %d %s" % [n, Db.item_name(fuel_id()).to_lower()]


func describe() -> String:
	return "%s  %d kW\n%s\n[E] load %s" % [title(), int(output_kw()), status, Db.item_name(fuel_id()).to_lower()]


func held_items() -> Dictionary:
	return {fuel_id(): fuel} if fuel > 0 else {}


func save_state() -> Dictionary:
	return {"cells": fuel, "burn": burn}


func load_state(d: Dictionary) -> void:
	fuel = int(d.get("cells", 0))
	burn = d.get("burn", 0.0)
