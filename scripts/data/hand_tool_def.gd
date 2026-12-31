class_name HandToolDef
extends Resource
## One version of the handheld mining drill.

@export var id: StringName
@export var display_name := ""
## Containment tier at which its work order opens.
@export var unlock_tier := 0
## Parts paid at the lander to have it sent down (empty: carried from the start).
@export var work_order: Dictionary = {}
## The hardest ground it cuts (1 to 4). Rock hardens with depth.
@export var hardness := 1
## Radius of each bite out of the rock, in metres.
@export var radius := 1.1
## How fast it cuts, in cubic metres of solid ground a minute. This is the
## number that sets how hand mining feels: tune it here and in the .tres files.
@export var rate_m3_per_min := 10.0
## Shortest time between bites while the trigger is held.
@export var interval := 0.14
@export var reach := 4.5
## Suit power used per bite.
@export var power_per_bite := 0.25
@export var color := Color(0.33, 0.62, 0.36)
