class_name HandToolDef
extends Resource
## One version of the handheld mining drill.

@export var id: StringName
@export var display_name := ""
@export var unlock_tier := 0
## Radius of each bite out of the rock, in metres.
@export var radius := 1.1
## Seconds between bites while the trigger is held.
@export var interval := 0.14
@export var reach := 4.5
## Suit power used per bite.
@export var power_per_bite := 0.25
@export var color := Color(0.33, 0.62, 0.36)
