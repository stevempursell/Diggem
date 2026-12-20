class_name ItemDef
extends Resource
## Anything that can sit in the suit pack, in a machine or on a conveyor.

@export var id: StringName
@export var display_name := ""
@export var color := Color.WHITE
## Raw material that comes out of the ground.
@export var is_ore := false
## Accepted by launch pads as part of a delivery.
@export var deliverable := false
