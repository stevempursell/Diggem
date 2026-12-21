class_name RequestDef
extends Resource
## A field request from Lattice Control: hand these items in at the lander for
## an upgrade. One is open at a time, in `order`, once its tier is reached.
## They give the player something to do with their own hands while the belts
## run between deliveries.

@export var id: StringName
@export var order := 0
@export var min_tier := 1
## What Control says when it opens.
@export_multiline var radio := ""
## Short line for the HUD.
@export var title := ""
@export var items: Dictionary = {}
## One of: pack (extra pack space), suit (extra suit power), drill (cut rate, as a fraction).
@export var reward: StringName = &"pack"
@export var amount := 0.0
