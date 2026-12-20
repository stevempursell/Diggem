class_name MachineDef
extends Resource
## A buildable thing that sits on the build grid.

@export var id: StringName
@export var display_name := ""
@export_multiline var description := ""
## Which simulation class runs it: drill, conveyor, hopper, smelter, launch_pad.
@export var kind: StringName
@export var model: PackedScene
## Size in build-grid cells (each cell is Factory.CELL metres across).
@export var footprint := Vector2i(1, 1)
## Item id -> count.
@export var cost: Dictionary = {}
## Delivery tier that has to be reached before it can be built.
@export var unlock_tier := 0
@export var hotkey_order := 0
## Parts paid once at the lander to unlock it (empty: free once its tier is reached).
@export var work_order: Dictionary = {}
## Height of its collision box, in metres.
@export var collision_height := 1.5
