class_name Battery
extends Machine
## Stores spare power and gives it back when the grid runs short,
## which is what carries a solar site through the night.

const CAPACITY_KJ := 3000.0
const RATE_KW := 20.0

var charge := 0.0


func fill() -> float:
	return charge / CAPACITY_KJ


func tick(_dt: float) -> void:
	status = "%d%% charged" % int(fill() * 100)
	spinning = false


func describe() -> String:
	return "Battery  %s  (%d kJ)" % [status, int(charge)]


func save_state() -> Dictionary:
	return {"charge": charge}


func load_state(d: Dictionary) -> void:
	charge = d.get("charge", 0.0)
