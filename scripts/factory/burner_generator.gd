class_name BurnerGenerator
extends LumenGenerator
## The first power you can build: burns raw cinderite for a modest 10 kW.
## It only burns while something on the grid wants power, so fuel is not wasted.


func fuel_id() -> StringName:
	return &"cinderite_ore"


func output_kw() -> float:
	return 10.0


func seconds_per_fuel() -> float:
	return 20.0


func title() -> String:
	return "Burner generator"
