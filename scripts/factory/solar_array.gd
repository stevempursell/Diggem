class_name SolarArray
extends Machine
## Feeds the site grid from sunlight: full output at midday, nothing at night,
## very little in an ion storm.

const PEAK_KW := 6.0


func power_supply() -> float:
	return PEAK_KW * (factory.clock.solar() if factory.clock else 1.0)


func tick(_dt: float) -> void:
	status = "%.1f kW" % power_supply()


func describe() -> String:
	return "Solar array  %s of %d kW peak" % [status, int(PEAK_KW)]
